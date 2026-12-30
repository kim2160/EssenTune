// Native-only fixture for the EdgeTX color radio compatibility matrix.
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <memory>
#include <string>
#include "tests/gtests.h"
#include "location.h"
#include "hal/adc_driver.h"
#include "hal/module_port.h"
#include "pulses/crossfire.h"
#include "pulses/pulses.h"
#include "crc.h"
#include "bitmapbuffer.h"
#include "lua/lua_api.h"
#include "lua/lua_states.h"
#include "telemetry/crossfire.h"
#include "telemetry/telemetry_sensors.h"
#include "telemetry/frsky.h"

#if !defined(SIMU) || !defined(PCBHORUS) || defined(BOOT) || !defined(LUA)
#error This scenario runner is for native color radio simulation only.
#endif

static_assert(LCD_W == ACRO_LCD_W && LCD_H == ACRO_LCD_H, "Unexpected native LCD dimensions");

namespace {
struct LuaHeap {
  size_t current = 0, peak = 0;
  static void *allocate(void *ctx, void *ptr, size_t from, size_t to) {
    auto &heap = *static_cast<LuaHeap *>(ctx);
    if (!ptr) from = 0; // Lua can pass a type code on first allocation.
    if (!to) {
      std::free(ptr);
      heap.current -= from;
      return nullptr;
    }
    void *result = std::realloc(ptr, to);
    if (result) {
      heap.current = heap.current - from + to;
      if (heap.current > heap.peak) heap.peak = heap.current;
    }
    return result;
  }
};

int capture(lua_State *L) {
  const char *name = luaL_checkstring(L, 1);
  if (!*name || strlen(name)>100 ||
      strspn(name, "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ-_") != strlen(name))
    return luaL_error(L, "capture expects a simple file stem");
  std::string path = std::string(name) + ".raw";
  FILE *f = fopen(path.c_str(), "wb");
  if (!f) return luaL_error(L, "cannot open capture");
  size_t written = fwrite(luaLcdBuffer->getData(), 2, LCD_W * LCD_H, f);
  if (fclose(f) || written != LCD_W * LCD_H) return luaL_error(L, "capture failed");
  return 0;
}

int nativeFM(lua_State *L) {
  const char *mode = luaL_checkstring(L, 1);
  if (!*mode) {
    telemetryStreaming = 0;
    telemetryData.rssi.reset();
    telemetryData.telemetryValid = 0;
    for (auto &item: telemetryItems) if (item.isAvailable()) item.setOld();
    return 0;
  }
  telemetryStreaming = TELEMETRY_TIMEOUT10ms;
  telemetryData.rssi.set(98);
  telemetryData.telemetryValid = 1;
  int index = 0;
  auto sensor = [&index](uint8_t id, uint8_t instance, int32_t value, uint32_t unit, uint8_t prec=0) {
    crossfireSetDefault(index++, id, instance);
    setTelemetryValue(PROTOCOL_TELEMETRY_CROSSFIRE, id, 0, instance, value, unit, prec);
  };
  sensor(BATTERY_ID, 0, 38, UNIT_VOLTS, 1);
  sensor(BATTERY_ID, 1, 42, UNIT_AMPS, 1);
  sensor(BATTERY_ID, 2, 182, UNIT_MAH);
  sensor(LINK_ID, 0, -62, UNIT_DBM);
  sensor(LINK_ID, 2, 98, UNIT_PERCENT);
  sensor(LINK_ID, 3, 9, UNIT_DB);
  sensor(LINK_ID, 6, 250, UNIT_MILLIWATTS);
  sensor(GPS_ID, 2, 420, UNIT_KMH, 1);
  sensor(GPS_ID, 5, 12, UNIT_RAW);
  sensor(BARO_ALT_ID, 0, 1850, UNIT_METERS, 2);
  if (lua_toboolean(L, 2)) return 0; // live receiver, no model FM sensor
  crossfireSetDefault(index, FLIGHT_MODE_ID, 0);
  setTelemetryText(PROTOCOL_TELEMETRY_CROSSFIRE, FLIGHT_MODE_ID, 0, 0, mode);
  return 0;
}

// Simulate the wire, leaving EdgeTX's Lua API, TX buffer, frame parser
// and RX queue in the loop. No UART is opened.
int nativeCRSF(lua_State *L) {
  const char *op = luaL_checkstring(L, 1);
  auto &out = outputTelemetryBuffer;
  if (!strcmp(op, "init")) {
    g_model.moduleData[INTERNAL_MODULE].type = MODULE_TYPE_CROSSFIRE;
    moduleState[INTERNAL_MODULE].protocol = PROTOCOL_CHANNELS_CROSSFIRE;
    out.reset();
    return 0;
  }
  if (!strcmp(op, "tx")) {
    auto *frame = out.data;
    const int n = out.size;
    if (out.destination != 0 || n < 4 || frame[0] != MODULE_ADDRESS ||
        frame[1] != n - 2 || crc8(frame + 2, n - 3) != frame[n - 1])
      return luaL_error(L, "invalid outbound CRSF frame");
    lua_pushinteger(L, frame[2]);
    lua_createtable(L, n - 4, 0);
    for (int i = 3; i < n - 1; ++i) {
      lua_pushinteger(L, frame[i]);
      lua_rawseti(L, -2, i - 2);
    }
    out.reset();
    return 2;
  }
  if (!strcmp(op, "rx")) {
    uint8_t frame[64], scratch[TELEMETRY_RX_PACKET_SIZE], pending = 0;
    luaL_checktype(L, 3, LUA_TTABLE);
    const auto n = luaL_len(L, 3);
    if (n < 0 || n > 60) return luaL_error(L, "invalid CRSF payload size");
    frame[0] = RADIO_ADDRESS;
    frame[1] = n + 2;
    frame[2] = luaL_checkinteger(L, 2);
    for (int i = 1; i <= n; ++i) {
      lua_rawgeti(L, 3, i);
      frame[i + 2] = luaL_checkinteger(L, -1);
      lua_pop(L, 1);
    }
    frame[n + 3] = crc8(frame + 2, n + 1);
    if (lua_toboolean(L, 4)) frame[n + 3] ^= 1;
    CrossfireDriver.processFrame(modulePortGetState(INTERNAL_MODULE),
                                 frame, n + 4, scratch, &pending);
    if (pending) return luaL_error(L, "incomplete CRSF frame");
    return 0;
  }
  return luaL_error(L, "unknown nativeCRSF command");
}

class Acro : public EdgeTxTest {
 protected:
  lua_State *L = nullptr;
  LuaHeap mem;
  std::unique_ptr<BitmapBuffer> screen;
  void SetUp() override {
    EdgeTxTest::SetUp();
    simuFatfsSetPaths("sd", nullptr);
    g_eeGeneral.stickMode = 1;
    g_model.throttleReversed = 0;
    for (auto &module : g_model.moduleData) module.type = MODULE_TYPE_NONE;
    strncpy(g_model.header.name, "HummingBird V4", sizeof(g_model.header.name));
    screen.reset(new BitmapBuffer(BMP_RGB565, LCD_W, LCD_H));
    ASSERT_NE(screen->addCanvas(nullptr), nullptr);
    luaLcdBuffer = screen.get();
    luaLcdAllowed = true;
    L = lua_newstate(LuaHeap::allocate, &mem);
    ASSERT_TRUE(L);
    luaRegisterLibraries(L);
    lua_register(L,"capture",capture);
    lua_register(L,"nativeFM",nativeFM);
    lua_register(L,"nativeCRSF",nativeCRSF);
    const char *file = std::getenv("ACRO_TEST_TOOL");
    const std::string path = std::string("/SCRIPTS/TOOLS/") + (file ? file : "ESSENTUNE.lua");
    const char *script = path.c_str();
    char name[RADIO_TOOL_NAME_MAXLEN+1] = {};
    ASSERT_TRUE(readToolName(name, script));
    ASSERT_STREQ(name, "EssenTune");
    ASSERT_EQ(luaLoadScriptFileToState(L, script, "T"), SCRIPT_OK);
    ASSERT_EQ(lua_pcall(L, 0, 1, 0), LUA_OK) << lua_tostring(L,-1);
    lua_setglobal(L, "tool");
    printf("Lua heap at load: %zu bytes, load peak: %zu bytes\n", mem.current, mem.peak);
  }
  void TearDown() override {
    luaLcdBuffer = nullptr;
    luaLcdAllowed = false;
    printf("Lua heap before close: %zu bytes, total peak: %zu bytes\n", mem.current, mem.peak);
    if (L) luaClose(&L);
    if (screen) screen->removeCanvas();
    simuFatfsSetPaths(TESTS_PATH, nullptr);
    EdgeTxTest::TearDown();
  }
};

TEST_F(Acro, Scenarios) {
  std::ifstream file("scenarios.lua", std::ios::binary);
  ASSERT_TRUE(file);
  std::string source((std::istreambuf_iterator<char>(file)),std::istreambuf_iterator<char>());
  const int err = luaL_dostring(L,source.c_str());
  ASSERT_EQ(err, 0) << lua_tostring(L,-1);
}
}
