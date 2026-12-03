#pragma semicolon 1
#pragma newdecls required
#include <sourcemod>
#include <sdktools>
#include <cstrike>
#include <sdkhooks>

public Plugin myinfo={name="Mirage lineup measurement",author="Codex",version="0.1"};
Handle switchCall;
int subject,phase,grenadeRef;
float aim[3],started,side;
bool jump,crouch,underhand;
bool sampleActive;
int sampleUserid;
public void OnPluginStart(){
 RegServerCmd("mirage_probe",Probe);
 RegServerCmd("mirage_positions",Positions);
 RegServerCmd("mirage_view",View);
 RegServerCmd("mirage_test_setup",Setup);
 RegServerCmd("mirage_test_flash",GiveFlash);
 HookEvent("smokegrenade_detonate",Smoke);
 HookEvent("round_start",ResetSample);
 GameData data=new GameData("sdkhooks.games");
 if(data!=null){StartPrepSDKCall(SDKCall_Player);if(PrepSDKCall_SetFromConf(data,SDKConf_Virtual,"Weapon_Switch")){PrepSDKCall_AddParameter(SDKType_CBaseEntity,SDKPass_Pointer);PrepSDKCall_AddParameter(SDKType_PlainOldData,SDKPass_Plain);PrepSDKCall_SetReturnInfo(SDKType_Bool,SDKPass_Plain);switchCall=EndPrepSDKCall();}delete data;}
}
bool Local(){char map[64];GetCurrentMap(map,sizeof(map));return !IsDedicatedServer()&&StrEqual(map,"de_mirage_rc1")&&FindConVar("sv_cheats").BoolValue;}
public Action GiveFlash(int args){if(!Local())return Plugin_Handled;for(int c=1;c<=MaxClients;c++)if(IsClientInGame(c)&&IsFakeClient(c)&&GetClientTeam(c)==2&&IsPlayerAlive(c))GivePlayerItem(c,"weapon_flashbang");return Plugin_Handled;}
public Action Setup(int args){if(!Local())return Plugin_Handled;for(int b=1;b<=MaxClients;b++)if(IsClientInGame(b)&&IsFakeClient(b)){int bomb=GetPlayerWeaponSlot(b,4);if(bomb>MaxClients){RemovePlayerItem(b,bomb);AcceptEntityInput(bomb,"Kill");}}for(int c=1;c<=MaxClients;c++)if(IsClientInGame(c)&&!IsFakeClient(c)){CS_SwitchTeam(c,CS_TEAM_T);CS_RespawnPlayer(c);float p[3]={1359.0,-311.0,100.0};float a[3]={0.0,-160.0,0.0};SetEntityMoveType(c,MOVETYPE_NOCLIP);TeleportEntity(c,p,a,NULL_VECTOR);}return Plugin_Handled;}
public Action View(int args){if(!Local()||args!=5)return Plugin_Handled;float p[3],a[3],zero[3];char value[32];for(int i=0;i<5;i++){GetCmdArg(i+1,value,sizeof(value));if(i<3)p[i]=StringToFloat(value);else a[i-3]=StringToFloat(value);}for(int c=1;c<=MaxClients;c++)if(IsClientInGame(c)&&!IsFakeClient(c)&&IsPlayerAlive(c)){SetEntityMoveType(c,MOVETYPE_NOCLIP);TeleportEntity(c,p,a,zero);}return Plugin_Handled;}
public void OnPluginEnd(){for(int c=1;c<=MaxClients;c++)if(IsClientInGame(c)&&!IsFakeClient(c)&&IsPlayerAlive(c)&&GetEntityMoveType(c)==MOVETYPE_NOCLIP)SetEntityMoveType(c,MOVETYPE_WALK);}
public Action Positions(int args){if(!Local())return Plugin_Handled;for(int c=1;c<=MaxClients;c++)if(IsClientInGame(c)&&IsPlayerAlive(c)){float p[3],a[3];GetClientAbsOrigin(c,p);GetClientEyeAngles(c,a);PrintToServer("POS %d %N team=%d xyz=%.1f %.1f %.1f aim=%.2f %.2f",c,c,GetClientTeam(c),p[0],p[1],p[2],a[0],a[1]);}return Plugin_Handled;}
public Action Probe(int args){
 if(!Local()||switchCall==null||(args!=7&&args!=8)){PrintToServer("mirage_probe x y z pitch yaw jump sidevelocity [underhand] (local cheats only)");return Plugin_Handled;}
 float values[7];char s[40];for(int i=0;i<7;i++){GetCmdArg(i+1,s,sizeof(s));values[i]=StringToFloat(s);}underhand=false;if(args==8){GetCmdArg(8,s,sizeof(s));underhand=StringToInt(s)!=0;}subject=0;
 for(int c=1;c<=MaxClients;c++)if(IsClientInGame(c)&&IsFakeClient(c)&&IsPlayerAlive(c)&&GetClientTeam(c)==2){subject=c;break;}
 if(!subject)return Plugin_Handled;
 float p[3],zero[3];for(int i=0;i<3;i++)p[i]=values[i];aim[0]=values[3];aim[1]=values[4];aim[2]=0.0;jump=values[5]==1.0||values[5]==3.0;crouch=values[5]>=2.0;side=values[6];
 float mins[3]={-16.0,-16.0,0.0},maxs[3]={16.0,16.0,72.0};
 TR_TraceHullFilter(p,p,mins,maxs,MASK_PLAYERSOLID,ProbeWorld);
 if(TR_StartSolid()){PrintToServer("PROBE rejected: standing hull intersects geometry");return Plugin_Handled;}
 TeleportEntity(subject,p,aim,zero);
 int e=GetPlayerWeaponSlot(subject,3);if(e>MaxClients){RemovePlayerItem(subject,e);AcceptEntityInput(e,"Kill");}
 e=GivePlayerItem(subject,"weapon_smokegrenade");if(e<=MaxClients)return Plugin_Handled;grenadeRef=EntIndexToEntRef(e);SDKCall(switchCall,subject,e,0);phase=1;started=GetGameTime();
 sampleActive=true;sampleUserid=GetClientUserId(subject);
 PrintToServer("PROBE begin %N userid=%d %.1f %.1f %.1f %.2f %.2f jump=%d side=%.1f",subject,sampleUserid,p[0],p[1],p[2],aim[0],aim[1],jump,side);return Plugin_Handled;
}
public bool ProbeWorld(int entity,int mask){return entity==0||entity>MaxClients;}
public Action OnPlayerRunCmd(int c,int &buttons,int &impulse,float velocity[3],float angles[3],int &weapon){
 if(!phase||c!=subject||!IsClientInGame(c)||!IsPlayerAlive(c))return Plugin_Continue;
 float t=GetGameTime()-started;buttons=0;weapon=0;velocity[0]=velocity[1]=velocity[2]=0.0;angles=aim;TeleportEntity(c,NULL_VECTOR,aim,NULL_VECTOR);
 if(crouch)buttons|=IN_DUCK;
 if(phase==1){int grenade=EntRefToEntIndex(grenadeRef);if(grenade<=MaxClients||t>3.0){LogMessage("PROBE ABORT equip failed");phase=0;return Plugin_Changed;}if(GetEntPropEnt(c,Prop_Send,"m_hActiveWeapon")!=grenade){SDKCall(switchCall,c,grenade,0);return Plugin_Changed;}phase=2;started=GetGameTime();t=0.0;}
 if(t>0.8&&t<1.5)buttons|=underhand?IN_ATTACK2:IN_ATTACK;
 if(t>=1.35&&t<1.65){velocity[1]=side;if(side>0)buttons|=IN_MOVERIGHT;else if(side<0)buttons|=IN_MOVELEFT;}
 if(t>=1.5&&phase==2){if(jump)buttons|=IN_JUMP;phase=3;}
 if(t>2.4)phase=0;
 return Plugin_Changed;
}
public void OnEntityCreated(int entity,const char[] classname){if(StrEqual(classname,"smokegrenade_projectile"))RequestFrame(Projectile,EntIndexToEntRef(entity));}
public void Projectile(any reference){int entity=EntRefToEntIndex(reference);if(entity<=MaxClients||!Local()||!sampleActive||GetEntPropEnt(entity,Prop_Send,"m_hThrower")!=subject)return;float p[3],v[3];GetEntPropVector(entity,Prop_Send,"m_vecOrigin",p);GetEntPropVector(entity,Prop_Data,"m_vecVelocity",v);LogMessage("PROBE LAUNCH userid=%d xyz=%.2f %.2f %.2f velocity=%.2f %.2f %.2f",sampleUserid,p[0],p[1],p[2],v[0],v[1],v[2]);}
public void ResetSample(Event e,const char[] name,bool dont){phase=0;sampleActive=false;}
public void Smoke(Event e,const char[] name,bool dont){if(!Local()||!sampleActive||e.GetInt("userid")!=sampleUserid)return;sampleActive=false;LogMessage("PROBE SMOKE userid=%d xyz=%.2f %.2f %.2f",e.GetInt("userid"),e.GetFloat("x"),e.GetFloat("y"),e.GetFloat("z"));PrintToServer("PROBE SMOKE userid=%d xyz=%.2f %.2f %.2f",e.GetInt("userid"),e.GetFloat("x"),e.GetFloat("y"),e.GetFloat("z"));}
