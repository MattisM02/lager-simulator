"""Fängt Abstürze der Engine (nur Windows): startet Godot unter Aufsicht und schreibt bei einem Speicherfehler
ein Abbild <logdatei>.1.dmp. Ohne das endet Godot ohne Fenster stumm mit Code 139.
  GODOT=<pfad zu Godot.exe, nicht _console> python tools/crash_trap.py <projekt> <logdatei> -s res://tools/play_first_order.gd -- <ordner>
GRENZE=<Sekunden> beendet zu lange Läufe."""
import ctypes as C, sys, os, struct, time
from ctypes import wintypes as W
k=C.WinDLL('kernel32',use_last_error=True); dh=C.WinDLL('dbghelp',use_last_error=True)
G=os.environ['GODOT']
class SI(C.Structure):
    _fields_=[('cb',W.DWORD),('a',W.LPWSTR),('b',W.LPWSTR),('c',W.LPWSTR)]+[(x,W.DWORD) for x in 'defghijk']+[('sw',W.WORD),('r2',W.WORD),('r3',C.c_void_p),('i',W.HANDLE),('o',W.HANDLE),('e',W.HANDLE)]
class PI(C.Structure): _fields_=[('hp',W.HANDLE),('ht',W.HANDLE),('pid',W.DWORD),('tid',W.DWORD)]
class SA(C.Structure): _fields_=[('n',W.DWORD),('p',C.c_void_p),('inh',W.BOOL)]
class EP(C.Structure): _pack_=4; _fields_=[('tid',W.DWORD),('ep',C.c_void_p),('client',W.BOOL)]
k.CreateFileW.restype=W.HANDLE; k.OpenThread.restype=W.HANDLE; k.CloseHandle.argtypes=[W.HANDLE]
k.GetThreadContext.argtypes=[W.HANDLE,C.c_void_p]; k.WaitForDebugEvent.argtypes=[C.c_void_p,W.DWORD]
dh.MiniDumpWriteDump.argtypes=[W.HANDLE,W.DWORD,W.HANDLE,W.DWORD,C.c_void_p,C.c_void_p,C.c_void_p]
proj,log,args=sys.argv[1],sys.argv[2],sys.argv[3:]
sa=SA(C.sizeof(SA),None,True)
h=k.CreateFileW(log,0x40000000,3,C.byref(sa),2,0x80,None)
if not os.environ.get('HEAPCHECK'): os.environ['_NO_DEBUG_HEAP']='1'
import subprocess
cmd=subprocess.list2cmdline([G,'--headless','--audio-driver','Dummy','--fixed-fps','60','--path',proj]+args)
si=SI(); si.cb=C.sizeof(SI); si.k=0x100; si.o=si.e=h; pi=PI()
assert k.CreateProcessW(G,C.create_unicode_buffer(cmd),None,None,True,0x2|0x08000000|0x4000,None,None,C.byref(si),C.byref(pi)),C.get_last_error()
ev=C.create_string_buffer(256); found=[]; code=None; t0=time.time(); limit=float(os.environ.get('GRENZE','1500'))
while True:
    if not k.WaitForDebugEvent(ev,2000):
        if time.time()-t0>limit: k.TerminateProcess(pi.hp,99)
        continue
    kind,pid,tid=struct.unpack_from('<III',ev.raw,0); cont=0x00010002
    if kind in(3,6):
        f=struct.unpack_from('<Q',ev.raw,16)[0]
        if f: k.CloseHandle(f)
    if kind==1:
        ec,fl,rec,addr,np=struct.unpack_from('<IIQQI',ev.raw,16); first=struct.unpack_from('<I',ev.raw,16+152)[0]
        if ec in(0x80000003,0x80000004): pass
        else: cont=0x80010001
        if ec in(0xC0000005,0xC0000374,0xC00000FD,0xC0000409,0xC000001D,0x80000003) and (len(found)<3) and not(ec==0x80000003 and not found and time.time()-t0<3):
            found.append(hex(ec)); p=f'{log}.{len(found)}.dmp'
            th=k.OpenThread(0x1FFFFF,False,tid); raw=C.create_string_buffer(1232+16); a=(C.addressof(raw)+15)&~15
            C.memset(a,0,1232); struct.pack_into('<I',(C.c_char*1232).from_address(a),0x30,0x10001F); k.GetThreadContext(th,a)
            er=C.create_string_buffer(ev.raw[16:16+152],152); ptr=(C.c_void_p*2)(C.addressof(er),a); mei=EP(tid,C.addressof(ptr),False)
            fh=k.CreateFileW(p,0x40000000,0,None,2,0x80,None)
            ok=dh.MiniDumpWriteDump(pi.hp,pid,fh,0x1|0x40|0x1000|0x4,C.byref(mei),None,None); k.CloseHandle(fh)
            print('FUND',hex(ec),'erste' if first else 'zweite',hex(addr),'nach',round(time.time()-t0),'s',p,ok,flush=True)
    if kind==5: code=struct.unpack_from('<I',ev.raw,16)[0]
    k.ContinueDebugEvent(pid,tid,cont)
    if kind==5: break
print('ENDE',hex(code),round(time.time()-t0),'s',log,found,flush=True)
