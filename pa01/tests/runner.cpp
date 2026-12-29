// Native-only fixture for the FlySky PA01. Matches the shared ACRO capture and telemetry helpers.
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <memory>
#include <string>
#include "tests/gtests.h"
#include "location.h"
#include "hal/adc_driver.h"
#include "bitmapbuffer.h"
#include "lua/lua_api.h"
#include "lua/lua_states.h"
#include "telemetry/crossfire.h"
#include "telemetry/telemetry_sensors.h"
#include "telemetry/frsky.h"

#if !defined(SIMU) || !defined(RADIO_PA01) || defined(BOOT) || !defined(LUA)
#error This scenario runner is for native PA01 simulation only.
#endif

static_assert(LCD_W == 320 && LCD_H == 240, "Expected the PA01 landscape LCD");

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
  crossfireSetDefault(index, FLIGHT_MODE_ID, 0);
  setTelemetryText(PROTOCOL_TELEMETRY_CROSSFIRE, FLIGHT_MODE_ID, 0, 0, mode);
  return 0;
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
    const char *script = "/SCRIPTS/TOOLS/PADEMO.lua";
    char name[RADIO_TOOL_NAME_MAXLEN+1] = {};
    ASSERT_TRUE(readToolName(name, script));
    ASSERT_STREQ(name, "ACRO Demo");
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
