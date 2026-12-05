#pragma semicolon 1
#pragma newdecls required
#include <sourcemod>
#include <sdktools>
public Plugin myinfo={name="Mirage RC1 T Tactics",author="Codex",version="0.1.8-dev"};
#define N 1024
float low[N][3],high[N][3],mid[N][3],corner[N][2];int flags[N],hop[N][10],goals[10],count;
int routes[3][2][5]={{{0,2,-1,-1,-1},{1,2,-1,-1,-1}},{{8,9,3,4,-1},{8,9,3,4,-1}},{{5,7,4,-1,-1},{8,9,3,4,-1}}};
int group[MAXPLAYERS+1],stage[MAXPLAYERS+1],next[MAXPLAYERS+1];
float update[MAXPLAYERS+1],moved[MAXPLAYERS+1],last[MAXPLAYERS+1][3],pauseUntil[MAXPLAYERS+1],expires;
float launchAt[MAXPLAYERS+1];
float jumpUntil[MAXPLAYERS+1],jumpPoint[MAXPLAYERS+1][3];
bool entered[MAXPLAYERS+1],active[MAXPLAYERS+1],ready,windowPrepared[MAXPLAYERS+1],smokeOwnerExited;
Handle utilitySwitch; int smokeOwner,smokePhase,smokeWeapon; float smokeSince,smokeReady,smokeExpires;
float smokeOrigin[3]={-1850.0,705.0,-39.0}, smokeExpected[3]={-2361.0,-38.0,-164.0};int plan=-1,exitOwner,queueSlot[MAXPLAYERS+1];
float midThrowOrigin[3]={1141.0,-95.0,-167.0};
float midExpected[3]={56.0,-363.0,-166.0};
float midReleaseAt, midApproachDeadline, crossSmokeExpires;
float vipOrigin[3]={325.0,-338.0,-166.0}, vipExpected[3]={-1161.0,-666.0,-166.0};
bool vipPhase, midReleased;
float vipExpires;
bool MarketGroup(int c){return plan==1 || (plan==2 && group[c]==1);}
bool MarketThrow(){return plan==1 || (plan==2 && midReleased);}
bool midCrossed[MAXPLAYERS+1];
bool waitingOnShort[MAXPLAYERS+1];
float marketDeadline;

public void OnPluginStart(){RegConsoleCmd("sm_mirage_plan",MenuCmd);RegServerCmd("mirage_test_plan",TestPlan);RegServerCmd("mirage_test_window",TestWindow);RegServerCmd("mirage_test_smoke_stage",TestSmokeStage);RegConsoleCmd("sm_mirage_status",Status);HookEvent("round_start",Start);HookEvent("round_end",End);HookEvent("bomb_planted",End);HookEventEx("smokegrenade_detonate",SmokeEvent);GameData data=new GameData("sdkhooks.games");if(data!=null){StartPrepSDKCall(SDKCall_Player);if(PrepSDKCall_SetFromConf(data,SDKConf_Virtual,"Weapon_Switch")){PrepSDKCall_AddParameter(SDKType_CBaseEntity,SDKPass_Pointer);PrepSDKCall_AddParameter(SDKType_PlainOldData,SDKPass_Plain);PrepSDKCall_SetReturnInfo(SDKType_Bool,SDKPass_Plain);utilitySwitch=EndPrepSDKCall();}delete data;}}
void Clear(){plan=-1;exitOwner=0;smokeOwner=0;smokePhase=0;smokeReady=0.0;smokeExpires=0.0;smokeOwnerExited=false;for(int c=1;c<=MaxClients;c++)active[c]=false;}
public void OnMapStart(){Clear();ready=false;char map[64];GetCurrentMap(map,sizeof(map));if(!StrEqual(map,"de_mirage_rc1"))return;char p[PLATFORM_MAX_PATH],line[512],v[19][32];BuildPath(Path_SM,p,sizeof(p),"configs/mirage_nav.txt");File f=OpenFile(p,"r");if(f==null)return;f.ReadLine(line,sizeof(line));ExplodeString(line," ",v,19,32);count=StringToInt(v[0]);if(count<1||count>N){delete f;return;}f.ReadLine(line,sizeof(line));ExplodeString(line," ",v,19,32);for(int j=0;j<10;j++)goals[j]=StringToInt(v[j]);for(int i=0;i<count;i++){if(!f.ReadLine(line,sizeof(line))){delete f;return;}TrimString(line);if(ExplodeString(line," ",v,19,32)!=19){delete f;return;}for(int j=0;j<3;j++){low[i][j]=StringToFloat(v[j]);high[i][j]=StringToFloat(v[j+3]);mid[i][j]=(low[i][j]+high[i][j])*0.5;}corner[i][0]=StringToFloat(v[17]);corner[i][1]=StringToFloat(v[18]);mid[i][2]=(low[i][2]+high[i][2]+corner[i][0]+corner[i][1])*0.25;flags[i]=StringToInt(v[6]);for(int j=0;j<10;j++)hop[i][j]=StringToInt(v[7+j]);}delete f;ready=true;LogMessage("Mirage NAV loaded %d areas",count);}
int Host(){if(IsDedicatedServer()||!ready)return 0;int host,n;for(int i=1;i<=MaxClients;i++)if(IsClientInGame(i)&&!IsFakeClient(i)){host=i;n++;}return n==1?host:0;}
public void Start(Event e,const char[] n,bool b){LogMessage("ROUND_START game_time=%.2f",GetGameTime());Clear();CreateTimer(0.4,Offer,_,TIMER_FLAG_NO_MAPCHANGE);}
public void End(Event e,const char[] n,bool b){LogMessage("END event=%s game_time=%.2f",n,GetGameTime());Clear();}
public Action Offer(Handle timer){int h=Host();if(h&&GetClientTeam(h)==2)Show(h);return Plugin_Stop;}
void Show(int c){Menu m=new Menu(Pick);m.SetTitle("Mirage T 战术（路线测试版）");m.AddItem("0","A 坡＋A 二楼夹击");m.AddItem("1","B 二楼快攻");m.AddItem("2","中路转 B 小夹击");m.AddItem("3","自由行动");m.Display(c,20);}
public Action MenuCmd(int c,int args){if(c>0&&Host()==c&&GetClientTeam(c)==2)Show(c);return Plugin_Handled;}
public int Pick(Menu m,MenuAction action,int c,int item){if(action==MenuAction_End)delete m;else if(action==MenuAction_Select){if(Host()!=c||GetClientTeam(c)!=2)return 0;Activate(c,item);}return 0;}
float Clamp(float x,float a,float b){return x<a?a:(x>b?b:x);}
float SurfaceZ(int i,const float p[3]){float u=Clamp((p[0]-low[i][0])/FloatMax(1.0,high[i][0]-low[i][0]),0.0,1.0),v=Clamp((p[1]-low[i][1])/FloatMax(1.0,high[i][1]-low[i][1]),0.0,1.0);return (1.0-v)*((1.0-u)*low[i][2]+u*corner[i][0])+v*((1.0-u)*corner[i][1]+u*high[i][2]);}
int routeArea[MAXPLAYERS+1];
float AreaDistance(int i,const float p[3],float limit){
 float x=p[0]-Clamp(p[0],low[i][0],high[i][0]);
 float y=p[1]-Clamp(p[1],low[i][1],high[i][1]);
 float horizontal=x*x+y*y;
 if(horizontal>limit)return horizontal;
 float z=p[2]-SurfaceZ(i,p);
 return horizontal+2.0*z*z;
}
int Area(float p[3],int hint=0){
 int best=(hint>=0 && hint<count)?hint:0;
 float score=AreaDistance(best,p,1.0e30);
 for(int i=0;i<count;i++){
  float d=AreaDistance(i,p,score);
  if(d<score || (d==score && i<best)){score=d;best=i;}
 }
 return best;
}
public Action OnPlayerRunCmd(int c,int &buttons,int &impulse,float vel[3],float angles[3],int &weapon){if(!active[c]||!ready||plan<0||!IsPlayerAlive(c)||GetClientTeam(c)!=2)return Plugin_Continue;if(GameRules_GetProp("m_bFreezePeriod")){launchAt[c]=GetGameTime()+float(queueSlot[c])*0.45;moved[c]=GetGameTime();expires=GetGameTime()+125.0;return Plugin_Continue;}float now=GetGameTime();if(now<launchAt[c]){vel[0]=vel[1]=vel[2]=0.0;buttons&=~(IN_FORWARD|IN_BACK|IN_MOVELEFT|IN_MOVERIGHT|IN_JUMP);moved[c]=now;return Plugin_Changed;}if(now>expires||!Host()){LogMessage("PLAN_STOP expiry=%d host=%d",now>expires,Host());Clear();return Plugin_Continue;}
 float p[3];GetClientAbsOrigin(c,p);if(plan==2 && MidUtility(c,p,buttons,vel,angles,weapon,now))return Plugin_Changed;if(plan<0 || !active[c])return Plugin_Continue;if(MarketGroup(c) && stage[c]>=3 && !entered[c] && p[0]<-1500.0 && p[1]<640.0){entered[c]=true;if(exitOwner==c)exitOwner=NextExit(c);LogMessage("ENTRY %N smoke_remaining=%.2f",c,smokeExpires-now);}
 OpenMarketEntry(now);if(MarketThrow() && smokePhase==5 && now>smokeExpires && NextExit(0)!=0){smokePhase=-1;LogMessage("SMOKE FAIL expired before execute completed");}if(exitOwner && (!IsClientInGame(exitOwner)||!IsPlayerAlive(exitOwner)||!active[exitOwner]))exitOwner=NextExit(exitOwner);
 if(MarketGroup(c) && stage[c]>=3 && !entered[c]){
  if(smokePhase<3 && smokeOwner && (!IsClientInGame(smokeOwner)||!IsPlayerAlive(smokeOwner)))smokePhase=-1;
  if(!MarketThrow()){
   vel[0]=vel[1]=vel[2]=0.0;buttons&=~(IN_FORWARD|IN_BACK|IN_MOVELEFT|IN_MOVERIGHT|IN_JUMP);moved[c]=now;return Plugin_Changed;
  }
  float gather[3];GatherPoint(c,gather);
  bool hold=smokePhase<0 || (c!=smokeOwner && smokePhase>=1 && smokePhase<5) || (c!=smokeOwner && smokePhase!=5 && GetVectorDistance(p,gather)<20.0)
  ;
  if(c==smokeOwner && smokePhase==0 && GetVectorDistance(p,smokeOrigin)<16.0){
   bool assembled=true;for(int mate=1;mate<=MaxClients;mate++)if(mate!=c&&MarketGroup(mate)&&active[mate]&&IsClientInGame(mate)&&IsPlayerAlive(mate)){
    float pos[3],goal[3];GetClientAbsOrigin(mate,pos);GatherPoint(mate,goal);if(stage[mate]<3||GetVectorDistance(pos,goal)>22.0)assembled=false;
   }
   if(!assembled)hold=true;
  }
  if(hold){vel[0]=vel[1]=vel[2]=0.0;buttons&=~(IN_FORWARD|IN_BACK|IN_MOVELEFT|IN_MOVERIGHT|IN_JUMP);moved[c]=now;return Plugin_Changed;}
  if(c==smokeOwner && smokePhase!=5 && (smokePhase>=1 || GetVectorDistance(p,smokeOrigin)<16.0))return SmokeRun(c,buttons,vel,angles,weapon,now);
 }if(buttons&IN_ATTACK){pauseUntil[c]=now+1.0;moved[c]=now;return Plugin_Continue;}if(now<pauseUntil[c])return Plugin_Continue;if(MarketThrow() && c==smokeOwner && smokePhase==5 && p[1]<640.0 && p[0]<-1500.0 && !smokeOwnerExited){smokeOwnerExited=true;smokeReady=now;LogMessage("SMOKE owner cleared window");}int g=routes[plan][group[c]][stage[c]];
 if(GetVectorDistance(p,mid[goals[g]])<80.0){stage[c]++;if(stage[c]>=5||routes[plan][group[c]][stage[c]]<0){active[c]=false;LogMessage("arrival %N",c);return Plugin_Continue;}g=routes[plan][group[c]][stage[c]];update[c]=0.0;moved[c]=now;last[c]=p;}
 if(now>=update[c]){routeArea[c]=Area(p,routeArea[c]);next[c]=hop[routeArea[c]][g];update[c]=now+0.05;if(GetVectorDistance(p,last[c])>20.0){last[c]=p;moved[c]=now;}}
 if(next[c]<0||next[c]>=count||now-moved[c]>5.0){active[c]=false;LogMessage("fallback %N stage=%d area=%d next=%d xyz=%.1f %.1f %.1f",c,stage[c],Area(p),next[c],p[0],p[1],p[2]);return Plugin_Continue;}
 float target[3];Portal(routeArea[c],next[c],p,target);int step=next[c];if(MarketGroup(c) && stage[c]>=3 && smokePhase==0 && p[0]<-1640.0 && p[2]>-65.0)GatherPoint(c,target);bool palaceDrop=(plan==0 && group[c]==1 && stage[c]==1 && p[0]>-110.0 && p[0]<130.0 && p[1]>-2180.0 && p[1]<-1910.0 && p[2]>-70.0 && p[2]<20.0);if(palaceDrop){target[0]=-160.0;target[1]=Clamp(p[1],-2110.0,-1980.0);target[2]=p[2];}
 bool appsExit=!(MarketGroup(c) && (!MarketThrow() || smokePhase!=5)) && (p[0]>-1970.0 && p[0]<-1640.0 && p[1]>650.0 && p[1]<830.0 && p[2]>-65.0 && g==4);bool waiting=false;if(appsExit){if(exitOwner && (!active[exitOwner]||!IsClientInGame(exitOwner)||!IsPlayerAlive(exitOwner)))exitOwner=0;if(!exitOwner)exitOwner=c;waiting=exitOwner!=c;target[0]=-1700.0;if(FloatAbs(p[0]+1700.0)<24.0 && p[1]>=775.0)windowPrepared[c]=true;target[1]=!windowPrepared[c]?785.0:590.0;target[2]=p[2];if(waiting){ExitQueuePoint(c,target);moved[c]=now;}}if(now<jumpUntil[c])target=jumpPoint[c];float d[3],a[3];MakeVectorFromPoints(p,target,d);d[2]=0.0;GetVectorAngles(d,a);angles[0]=0.0;angles[1]=a[1];angles[2]=0.0;TeleportEntity(c,NULL_VECTOR,angles,NULL_VECTOR);
 buttons&=~(IN_BACK|IN_MOVELEFT|IN_MOVERIGHT|IN_SPEED|IN_WALK|IN_DUCK|IN_JUMP);buttons|=IN_FORWARD;vel[0]=Clamp(GetVectorLength(d)*5.0,80.0,240.0);vel[1]=0.0;vel[2]=0.0;if(flags[next[c]]&1)buttons|=IN_DUCK;if(waiting){vel[0]=GetVectorLength(d)<8.0?0.0:Clamp(GetVectorLength(d)*5.0,60.0,240.0);if(vel[0]==0.0)buttons&=~IN_FORWARD;}else if(appsExit){if(now<jumpUntil[c]){buttons|=IN_DUCK;vel[0]=240.0;}else if(windowPrepared[c] && FloatAbs(p[0]+1700.0)<24.0 && p[1]<710.0 && now>jumpUntil[c]+0.15 && (GetEntityFlags(c)&FL_ONGROUND)){buttons|=IN_JUMP;jumpUntil[c]=now+0.55;jumpPoint[c][0]=-1700.0;jumpPoint[c][1]=590.0;jumpPoint[c][2]=p[2];vel[0]=240.0;}else vel[0]=240.0;}else if(palaceDrop){if(now<jumpUntil[c]){buttons|=IN_DUCK;vel[0]=240.0;}else if(now>jumpUntil[c]+0.15 && (GetEntityFlags(c)&FL_ONGROUND)){buttons|=IN_JUMP;jumpUntil[c]=now+0.65;jumpPoint[c]=target;vel[0]=240.0;}}else if(now<jumpUntil[c]){buttons|=IN_DUCK;vel[0]=240.0;}else if(now>jumpUntil[c]+0.15 && (GetEntityFlags(c)&FL_ONGROUND) && ((flags[next[c]]&2)||(mid[step][2]-p[2]>18.0 && GetVectorLength(d)<115.0)||now-moved[c]>1.1)){buttons|=IN_JUMP;jumpUntil[c]=now+0.55;jumpPoint[c]=target;vel[0]=240.0;}return Plugin_Changed;}
public Action Status(int c,int args){ReplyToCommand(c,"Mirage ready=%d areas=%d plan=%d",ready,count,plan+1);for(int i=1;i<=MaxClients;i++)if(active[i]&&IsClientInGame(i)&&IsPlayerAlive(i)){float p[3];GetClientAbsOrigin(i,p);ReplyToCommand(c,"BOT %N group=%d stage=%d goal=%d area=%d next=%d xyz=%.0f %.0f %.0f",i,group[i],stage[i],routes[plan][group[i]][stage[i]],Area(p),next[i],p[0],p[1],p[2]);}return Plugin_Handled;}




void Portal(int from,int to,const float position[3],float target[3]) {
 target=mid[to];
 if(from==to)return;
 // Cross the shared edge first; a diagonal to the next center can hit a corner.
 float loX=FloatMax(low[from][0],low[to][0]),hiX=FloatMin(high[from][0],high[to][0]);
 float loY=FloatMax(low[from][1],low[to][1]),hiY=FloatMin(high[from][1],high[to][1]);
 if(loX>hiX+2.0||loY>hiY+2.0)return;
 float portal[3];portal[0]=(loX+hiX)*0.5;portal[1]=(loY+hiY)*0.5;portal[2]=position[2];
 if(hiX-loX>40.0)portal[0]=Clamp(position[0],loX+20.0,hiX-20.0);
 if(hiY-loY>40.0)portal[1]=Clamp(position[1],loY+20.0,hiY-20.0);
 float delta[3];MakeVectorFromPoints(portal,mid[to],delta);delta[2]=0.0;NormalizeVector(delta,delta);
 // Slightly beyond the portal prevents oscillating on the area boundary.
 target[0]=portal[0]+delta[0]*24.0;target[1]=portal[1]+delta[1]*24.0;
}
float FloatMax(float a,float b){return a>b?a:b;}
float FloatMin(float a,float b){return a<b?a:b;}

// Called only for active T bots during the mid/B split.
void OpenMarketEntry(float now){
 if(smokePhase!=4 || !MarketThrow() || now<smokeReady)return;
 smokePhase=5;exitOwner=NextExit(0);
 LogMessage("SMOKE bloomed, attack released");
}
bool AvailableMarketRunner(int c){
 return c>0 && active[c] && group[c]==1 && IsClientInGame(c) && IsPlayerAlive(c) && GetClientTeam(c)==2;
}

int ClosestMarketRunner(){
 int chosen;
 float best=1.0e10, pos[3];
 for(int i=1;i<=MaxClients;i++){
  if(!AvailableMarketRunner(i))continue;
  GetClientAbsOrigin(i,pos);
  float distance=GetVectorDistance(pos,smokeOrigin);
  if(distance<best){best=distance;chosen=i;}
 }
 return chosen;
}

bool MidUtility(int c,const float p[3],int &buttons,float vel[3],float angles[3],int &weapon,float now){
 if(midReleased){
  OpenMarketEntry(now);
  if(smokePhase==0 && !AvailableMarketRunner(smokeOwner))smokeOwner=ClosestMarketRunner();
  bool lostRunner=smokePhase>=0 && smokePhase<3 && !AvailableMarketRunner(smokeOwner);
  if(lostRunner || smokePhase<0 || (smokePhase<4 && now>marketDeadline)){
   LogMessage("MID split cancelled: market unavailable phase=%d",smokePhase);
   PrintToChatAll("[Mirage] 超市烟未到位，队友恢复自由行动。");
   Clear();return false;
  }
  if(group[c]==0 && !midCrossed[c] && p[0]<290.0 && p[1]<-240.0){
   midCrossed[c]=true;
   if(now>=vipExpires){
    active[c]=false;LogMessage("MID VIP expired before %N crossed; native AI resumed",c);
   }else LogMessage("MID crossing %N VIP_remaining=%.2f cross_remaining=%.2f",c,vipExpires-now,crossSmokeExpires-now);
  }
  if(group[c]==0 && (stage[c]==2 || (stage[c]==1 && GetVectorDistance(p,mid[goals[7]])<128.0))){
   if(smokePhase!=5){
    if(!waitingOnShort[c])LogMessage("SHORT holding %N",c);
    waitingOnShort[c]=true;moved[c]=now;
    buttons&=~(IN_FORWARD|IN_BACK|IN_MOVELEFT|IN_MOVERIGHT|IN_JUMP);
    vel[0]=vel[1]=vel[2]=0.0;
    return true;
   }
   if(waitingOnShort[c]){
    LogMessage("SHORT released %N market_remaining=%.2f",c,smokeExpires-now);
    waitingOnShort[c]=false;
   }
  }
  return false;
 }
 if(smokePhase==4 && now>=smokeReady){
  if(!vipPhase){
   LogMessage("MID crossing smoke bloomed; staging VIP throw");
   int chosen;
   float best=1.0e10,pos[3];
   for(int i=1;i<=MaxClients;i++){
    if(!active[i] || group[i]!=0 || !IsClientInGame(i) || !IsPlayerAlive(i) || GetClientTeam(i)!=2)continue;
    GetClientAbsOrigin(i,pos);
    float distance=GetVectorDistance(pos,vipOrigin);
    if(distance<best){best=distance;chosen=i;}
   }
   crossSmokeExpires=smokeExpires;
   vipPhase=true;smokeOwner=chosen;smokePhase=0;midApproachDeadline=now+22.0;
  }else{
   midReleased=true;vipExpires=smokeExpires;
   smokeOwner=ClosestMarketRunner();smokePhase=0;marketDeadline=now+40.0;
   LogMessage("MID VIP smoke bloomed; crossing open");
   return false;
  }
 }
 if(smokePhase<0 || (smokePhase<3 && (!smokeOwner || !IsClientInGame(smokeOwner) || !IsPlayerAlive(smokeOwner))) ||
    (smokePhase==0 && now>midApproachDeadline) || (smokePhase==3 && now-midReleaseAt>9.0)){
  PrintToChatAll("[Mirage] 中路烟未到位，本次夹击取消。");
  float pos[3];
  if(smokeOwner && IsClientInGame(smokeOwner))GetClientAbsOrigin(smokeOwner,pos);
  LogMessage("MID abort phase=%d vip=%d owner=%d position=%.1f %.1f %.1f",smokePhase,vipPhase,smokeOwner,pos[0],pos[1],pos[2]);
  Clear();
  return false;
 }
 if(c==smokeOwner && smokePhase<=3){
  moved[c]=now;
  if(smokePhase==0){
   if(!vipPhase && ThrowMarkOccupied(midThrowOrigin,c)){
    if(!SelectCrossMark(c)){
     buttons&=~(IN_FORWARD|IN_BACK|IN_MOVELEFT|IN_MOVERIGHT|IN_JUMP);
     vel[0]=vel[1]=vel[2]=0.0;
     return true;
    }
   }
   float delta[3];
   if(vipPhase){
    // Follow the regular NAV route through the corridor until near the mark.
    if(GetVectorDistance(p,vipOrigin)>110.0)return false;
    MakeVectorFromPoints(p,vipOrigin,delta);
   }else MakeVectorFromPoints(p,midThrowOrigin,delta); delta[2]=0.0;
   float distance=GetVectorLength(delta);
   if(distance>4.0){
    GetVectorAngles(delta,angles); TeleportEntity(c,NULL_VECTOR,angles,NULL_VECTOR);
    buttons=IN_FORWARD; vel[0]=Clamp(distance*5.0,10.0,220.0);vel[1]=vel[2]=0.0;
    return true;
   }
  }
  SmokeRun(c,buttons,vel,angles,weapon,now);
  return true;
 }
 if(group[c]!=0)return false;
 if(smokePhase!=5 && p[0]<500.0 && p[1]<-150.0){
  buttons &= ~(IN_FORWARD|IN_BACK|IN_MOVELEFT|IN_MOVERIGHT|IN_JUMP);
  vel[0]=vel[1]=vel[2]=0.0;moved[c]=now;
  return true;
 }
 return false;
}

bool ThrowMarkOccupied(const float mark[3],int owner){
 float pos[3];
 for(int i=1;i<=MaxClients;i++){
  if(i==owner || !IsClientInGame(i) || !IsPlayerAlive(i))continue;
  GetClientAbsOrigin(i,pos);
  float dx=pos[0]-mark[0],dy=pos[1]-mark[1];
  if(dx*dx+dy*dy<40.0*40.0 && FloatAbs(pos[2]-mark[2])<72.0)return true;
 }
 return false;
}
bool SelectCrossMark(int owner){
 float marks[2][3]={{1141.0,-95.0,-167.0},{1141.0,-150.0,-167.0}};
 for(int i=0;i<2;i++){
  if(ThrowMarkOccupied(marks[i],owner))continue;
  midThrowOrigin=marks[i];
  midExpected[0]=i==0?56.0:55.0;
  midExpected[1]=i==0?-363.0:-402.0;
  midExpected[2]=-166.0;
  LogMessage("MID cross mark=%d owner=%N origin=%.0f %.0f",i,owner,marks[i][0],marks[i][1]);
  return true;
 }
 return false;
}
void AssignMidThrower(){
 vipPhase=false;midReleased=false;
 midThrowOrigin[0]=1141.0;midThrowOrigin[1]=-95.0;midThrowOrigin[2]=-167.0;
 midExpected[0]=56.0;midExpected[1]=-363.0;midExpected[2]=-166.0;
 float best=1.0e10;
 for(int c=1;c<=MaxClients;c++){
  midCrossed[c]=false;
  waitingOnShort[c]=false;
  if(!active[c])continue;
  float distance=GetVectorDistance(last[c],midThrowOrigin);
  if(distance<best){smokeOwner=c;best=distance;}
 }
 if(smokeOwner)SelectCrossMark(smokeOwner);
 midApproachDeadline=GetGameTime()+FindConVar("mp_freezetime").FloatValue+12.0;
}

void Activate(int c,int item){Clear();if(item==3)return;plan=item;int n;for(int i=1;i<=MaxClients;i++)if(IsClientInGame(i)&&IsFakeClient(i)&&IsPlayerAlive(i)&&GetClientTeam(i)==2){entered[i]=false;windowPrepared[i]=false;queueSlot[i]=n;launchAt[i]=GetGameTime()+float(n)*0.45;group[i]=n++%2;stage[i]=0;active[i]=true;update[i]=0.0;moved[i]=GetGameTime();pauseUntil[i]=0.0;jumpUntil[i]=0.0;GetClientAbsOrigin(i,last[i]);LogMessage("ASSIGN %N group=%d start=%.0f %.0f %.0f",i,group[i],last[i][0],last[i][1],last[i][2]);}expires=GetGameTime()+125.0;if(item==2)AssignMidThrower();if(item==1){for(int i=1;i<=MaxClients;i++)if(active[i]){smokeOwner=i;break;}}PrintToChat(c,"[Mirage] %d BOT executing plan %d.",n,plan+1);LogMessage("plan=%d bots=%d",plan+1,n);}
public Action TestPlan(int args){int c=Host();if(!c||!FindConVar("sv_cheats").BoolValue||GetClientTeam(c)!=2)return Plugin_Handled;char arg[8];GetCmdArg(1,arg,sizeof(arg));int item=StringToInt(arg)-1;if(item>=0&&item<4)Activate(c,item);return Plugin_Handled;}

int NextExit(int previous){int chosen,best=999;for(int c=1;c<=MaxClients;c++)if(c!=previous&&MarketGroup(c)&&active[c]&&!entered[c]&&IsClientInGame(c)&&IsPlayerAlive(c)&&stage[c]>=3&&queueSlot[c]<best){chosen=c;best=queueSlot[c];}return chosen;}
// Followers advance to the run-up while the previous BOT clears the window.
// Keep hull separation; this does not teleport players or bypass smoke gating.
void ExitQueuePoint(int client,float p[3]){
 int rank;
 for(int c=1;c<=MaxClients;c++)
  if(c!=exitOwner && MarketGroup(c) && active[c] && !entered[c] && IsClientInGame(c) && IsPlayerAlive(c)
   && stage[c]>=3 && queueSlot[c]<queueSlot[client])rank++;
 p[0]=-1750.0-48.0*float(rank);p[1]=815.0;p[2]=-39.0;
}
void GatherPoint(int c,float p[3]){if(c==smokeOwner){p=smokeOrigin;return;}p[0]=-1780.0-50.0*float(queueSlot[c]-1);p[1]=790.0;p[2]=-39.0;}
Action SmokeRun(int c,int &buttons,float velocity[3],float angles[3],int &weapon,float now){
 velocity[0]=velocity[1]=velocity[2]=0.0; buttons &= ~(IN_FORWARD|IN_BACK|IN_MOVELEFT|IN_MOVERIGHT|IN_JUMP|IN_ATTACK|IN_ATTACK2);weapon=0;moved[c]=now;
 if(smokePhase==0){if(utilitySwitch==null){smokePhase=-1;LogMessage("SMOKE FAIL missing switch sdkcall");return Plugin_Changed;}int grenade=-1;while((grenade=FindEntityByClassname(grenade,"weapon_smokegrenade"))!=-1)if(GetEntPropEnt(grenade,Prop_Send,"m_hOwnerEntity")==c)break;if(grenade<=MaxClients)grenade=GivePlayerItem(c,"weapon_smokegrenade");if(grenade<=MaxClients){smokePhase=-1;LogMessage("SMOKE FAIL no grenade");return Plugin_Changed;}char cls[64];GetEntityClassname(grenade,cls,sizeof(cls));if(!StrEqual(cls,"weapon_smokegrenade")){smokePhase=-1;LogMessage("SMOKE FAIL slot has %s",cls);return Plugin_Changed;}smokeWeapon=EntIndexToEntRef(grenade);smokePhase=1;smokeSince=now;SDKCall(utilitySwitch,c,grenade,0);LogMessage("SMOKE start owner=%N",c);}
 if(smokePhase==1){int grenade=EntRefToEntIndex(smokeWeapon);if(grenade<=MaxClients || now-smokeSince>3.0){smokePhase=-1;LogMessage("SMOKE FAIL equip");return Plugin_Changed;}if(GetEntPropEnt(c,Prop_Send,"m_hActiveWeapon")!=grenade){SDKCall(utilitySwitch,c,grenade,0);return Plugin_Changed;}smokePhase=2;smokeSince=now;}
 float aim[3]={-12.0,-120.0,0.0};
 if(!MarketThrow() && vipPhase){aim[0]=-24.0;aim[1]=-169.0;}
 if(!MarketThrow() && !vipPhase){
  aim[0]=-54.0;aim[1]=-144.0;
  if((smokePhase==2 && now-smokeSince>=1.35) || (smokePhase==3 && now-midReleaseAt<0.15)){
   buttons|=IN_MOVERIGHT; velocity[1]=200.0;
  }
  if(smokePhase==2 && now-smokeSince>=1.5){buttons|=IN_JUMP;midReleaseAt=now;}
 }
 angles=aim;TeleportEntity(c,NULL_VECTOR,aim,NULL_VECTOR);
 if(smokePhase==2){if(now-smokeSince>0.8 && now-smokeSince<1.5)buttons|=IN_ATTACK;if(now-smokeSince>=1.5){smokePhase=3;smokeSince=now;midReleaseAt=now;LogMessage("SMOKE released owner=%N",c);}}
 if(smokePhase==3 && now-smokeSince>8.0){smokePhase=-1;LogMessage("SMOKE FAIL no confirmed detonation");}
 
 return Plugin_Changed;
}
public void SmokeEvent(Event e,const char[] name,bool silent){if((plan!=1 && plan!=2)||smokePhase!=3||GetClientOfUserId(e.GetInt("userid"))!=smokeOwner)return;float p[3];p[0]=e.GetFloat("x");p[1]=e.GetFloat("y");p[2]=e.GetFloat("z");float distance=!MarketThrow()?(vipPhase?GetVectorDistance(p,vipExpected):GetVectorDistance(p,midExpected)):GetVectorDistance(p,smokeExpected);if(distance>(MarketThrow()?90.0:45.0)){smokePhase=-1;LogMessage("SMOKE FAIL wrong landing %.0f %.0f %.0f distance=%.0f",p[0],p[1],p[2],distance);return;}smokePhase=4;smokeReady=GetGameTime()+1.5;smokeExpires=GetGameTime()+15.0;LogMessage("SMOKE landed %.0f %.0f %.0f",p[0],p[1],p[2]);}

public void OnClientDisconnect(int client){
 active[client]=false;
 if(exitOwner==client)exitOwner=0;
 if(smokeOwner!=client)return;
 smokeOwner=0;
 if(plan==2 && smokePhase>=4)return;
 // Reassign only before a throw starts; never attribute an in-flight grenade
 // to a new occupant of the disconnected client's slot.
 if(MarketThrow() && smokePhase==0){
  for(int c=1;c<=MaxClients;c++)if(c!=client && MarketGroup(c) && active[c] && IsClientInGame(c) && IsPlayerAlive(c) && GetClientTeam(c)==2){smokeOwner=c;LogMessage("SMOKE reassigned owner=%N",c);break;}
 }
 if(!smokeOwner){smokePhase=-1;LogMessage("SMOKE FAIL owner disconnected");}
}

public Action TestWindow(int args){
 if(!Host()||!FindConVar("sv_cheats").BoolValue)return Plugin_Handled;
 int host=Host();Activate(host,1);int c=smokeOwner;if(!c)return Plugin_Handled;
 float p[3]={-1850.0,705.0,-38.0},a[3]={0.0,0.0,0.0},v[3]={0.0,0.0,0.0};
 TeleportEntity(c,p,a,v);stage[c]=3;smokePhase=5;smokeReady=GetGameTime();smokeExpires=GetGameTime()+90.0;windowPrepared[c]=false;moved[c]=GetGameTime();last[c]=p;LogMessage("WINDOW TEST owner=%N",c);return Plugin_Handled;
}

// Console-only calibration command. This explicitly teleports test subjects;
// its results must never be labeled as a spawn-to-site route test.
public Action TestSmokeStage(int args){
 if(!Host()||!FindConVar("sv_cheats").BoolValue)return Plugin_Handled;
 Activate(Host(),1);
 float positions[4][3]={{-1850.0,705.0,-39.0},{-1237.0,680.0,-79.0},{-1170.0,700.0,-79.0},{-1300.0,700.0,-79.0}};
 float angles[3]={0.0,180.0,0.0},zero[3];int slot;
 for(int c=1;c<=MaxClients;c++)if(active[c]){
  if(slot>=4){active[c]=false;continue;}
  TeleportEntity(c,positions[slot],angles,zero);stage[c]=3;
  last[c]=positions[slot++];moved[c]=GetGameTime();launchAt[c]=GetGameTime();
 }
 LogMessage("STAGED TEST: subjects teleported; not end-to-end evidence");
 return Plugin_Handled;
}














