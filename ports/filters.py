"""Exercise the zero dynamic-filter regression on the unmodified SD package."""
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile

from bundle import ARCHIVE, HERE, TOOL, read, replace
from matrix import OUT, PEER
from native import SIZES, execute


SCENARIO = """
-- include peer
local enter,back=EVT_VIRTUAL_ENTER,EVT_VIRTUAL_EXIT
local plus,minus=EVT_VIRTUAL_NEXT,EVT_VIRTUAL_PREV
local function key(event,n)
  for i=1,n or 1 do
    now=now+5
    assert(tool.run(event or 0)==0)
  end
end
local function open()
  key(enter) key(nil,35)
end
local function connect()
  nativeFM("AIR*") tool.init() key(nil,40)
end

local original={table.unpack(db[92])}
local disabled={table.unpack(original)}
for i=30,37 do disabled[i]=0 end
local function confirm(pages,expected)
  local n=#writes
  key(plus) key(enter,pages) key(nil,115)
  assert(#writes==n+2 and writes[n+1]==93 and writes[n+2]==250,
         "Expected SET_FILTER_CONFIG and EEPROM_WRITE")
  assert(#db[92]==#expected)
  for i,v in ipairs(expected) do
    assert(db[92][i]==v,"Unexpected filter byte "..i)
  end

  -- The old bug sent both writes but failed verification and locked the
  -- tool. Ensure the next filter read succeeds before closing the session.
  key(enter)
  if pages==2 then key(minus,2) end -- Restore to Filters
  local before=requests
  open()
  assert(requests==before+3,"Filter read blocked after save or restore")
  key(back)
  assert(tool.run(back)==1)
end
local function restore(slot,expected)
  connect()
  key(minus) open() -- Restore
  key(plus,slot-1) open()
  confirm(2,expected)
end

connect()
key(plus,7) open() -- Filters
key(EVT_VIRTUAL_NEXT_PAGE,2) -- Dynamic
for i,pos in ipairs({30,32,34,36}) do
  local hz=original[pos]+256*original[pos+1]
  assert(hz>0)
  key(enter) key(EVT_VIRTUAL_PREV_PAGE,math.ceil(hz/10)) key(enter)
  if i<4 then key(plus) end
end
key(minus,13) key(enter) -- Review
assert(#writes==0)
confirm(1,disabled)
restore(1,original)
restore(2,disabled)
print("PASS dynamic LPFs at zero, Original and Previous restored byte for byte")
"""


def main():
    OUT.mkdir(exist_ok=True)
    with ZipFile(ARCHIVE) as archive:
        code = archive.read("SCRIPTS/TOOLS/TUNE.lua")
        assert code == TOOL.read_bytes()
    script = replace(read(HERE / "radio.lua"), "-- include release", SCENARIO)
    script = replace(script, "-- include peer", PEER)
    for model in SIZES:
        with TemporaryDirectory(dir=OUT) as tmp:
            work = Path(tmp)
            tool = work / "TUNE.lua"
            tool.write_bytes(code)
            log = execute(model, tool, script, work)
            print(model, *(line for line in log.splitlines() if line.startswith("PASS ")))


if __name__ == "__main__":
    main()
