"""Read Source NAV v16 geometry and adjacency."""
import math
import struct
import heapq
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / 'build/dust2-tactics'

def read_nav(path):
    data = path.read_bytes()
    pos = 0
    def read(fmt):
        nonlocal pos
        result = struct.unpack_from('<'+fmt, data, pos)
        pos += struct.calcsize('<'+fmt)
        return result[0] if len(result)==1 else result
    magic, version, sub, size = read('4I')
    assert (magic,version,sub)==(0xfeedface,16,1)
    read('B')
    places = ['']
    for _ in range(read('H')):
        length=read('H')
        places.append(data[pos:pos+length].rstrip(b'\0').decode())
        pos+=length
    read('B')
    areas={}
    for _ in range(read('I')):
        ident,flags=read('II')
        nw=read('3f'); se=read('3f'); ne,sw=read('2f')
        edges=[]
        for _ in range(4):
            edges.append([read('I') for _ in range(read('I'))])
        hide=read('B');pos+=hide*17
        for _ in range(read('I')):
            pos+=10
            spots=read('B');pos+=spots*5
        place=places[read('H')]
        for _ in range(2):
            ladders=read('I');pos+=ladders*4
        pos+=24
        vis=read('I');pos+=vis*5+4
        approach=read('B');pos+=14*approach
        areas[ident]=(nw,se,(ne,sw),edges,place,flags)
    assert all(e in areas for a in areas.values() for group in a[3] for e in group)
    return areas

def center(area):
    nw,se,*_=area
    return tuple((a+b)/2 for a,b in zip(nw,se))

