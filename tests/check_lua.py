"""Local syntax + pure rule tests using installed Lua 5.4 shared library (Linux)."""
import ctypes as C
from pathlib import Path
import os
os.chdir(Path(__file__).resolve().parents[1])
l=C.CDLL('liblua5.4.so.0'); l.luaL_newstate.restype=C.c_void_p
l.luaL_openlibs.argtypes=[C.c_void_p]; l.luaL_loadfilex.argtypes=[C.c_void_p,C.c_char_p,C.c_char_p]
l.lua_pcallk.argtypes=[C.c_void_p,C.c_int,C.c_int,C.c_int,C.c_longlong,C.c_void_p]
l.lua_tolstring.argtypes=[C.c_void_p,C.c_int,C.c_void_p];l.lua_tolstring.restype=C.c_char_p;l.lua_close.argtypes=[C.c_void_p]
for p in sorted(Path('.').rglob('*.lua')):
    s=l.luaL_newstate(); l.luaL_openlibs(s)
    code=l.luaL_loadfilex(s,str(p).encode(),None)
    if not code and p==Path('tests/rules.lua'): code=l.lua_pcallk(s,0,0,0,0,None)
    if code: raise RuntimeError(f'{p}: {l.lua_tolstring(s,-1,None)}')
    print('PASS',p);l.lua_close(s)
