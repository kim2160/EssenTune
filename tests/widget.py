"""Render passive widget callbacks via a private copy of the native T22 fixture."""
import sys

sys.dont_write_bytecode = True
import runner

tests = runner.HERE
src = tests.parent / "src"
work = runner.OUT / "widget"
work.mkdir(parents=True,exist_ok=True)


def write(path, data):
    if not path.exists() or path.read_bytes() != data.encode("utf-8"):
        path.write_bytes(data.encode("utf-8"))


# Keep the tool runner unchanged. Count every Lua VM instruction per callback.
instrument = """
static unsigned ops;
void tick(lua_State *, lua_Debug *) { ++ops; }
int budgetStart(lua_State *L) {
  ops = 0;
  lua_sethook(L,tick,LUA_MASKCOUNT,1);
  return 0;
}
int budgetEnd(lua_State *L) {
  lua_sethook(L,nullptr,0,0);
  printf("Widget callback: %u instructions\\n", ops);
  lua_pushinteger(L,ops);
  return 1;
}
"""
code = (tests/"runner.cpp").read_text(encoding="utf-8")
code = code.replace("class Acro :",instrument+"\nclass Acro :")
code = code.replace("luaRegisterLibraries(L);", """luaRegisterLibraries(L);
    lua_register(L,"budgetStart",budgetStart);
    lua_register(L,"budgetEnd",budgetEnd);""")
write(work/"runner.cpp",code)
runner.HERE = runner.OUT = work
runner.EXE = work / "widget-tests.exe"
runner.compile_fixture()

source = "local tele={}\n" + (src/"telemetry.lua").read_text(encoding="utf-8") + "\n"
source += (src/"widget.lua").read_text(encoding="utf-8")
wrapper = "-- toolName = TNS|Betaflight Tuner|TNE\nlocal function widgetModule()\n"
wrapper += source + "\nend\nlocal ui=widgetModule()\nreturn {init=init,run=run}\n"
write(work/"wrapper.lua",wrapper)
for piece in ("pages","transport","backup"):
    write(work/(piece+".lua"),"")
raise SystemExit(runner.run(work/"wrapper.lua",tests/"widget.lua"))
