#include <termux/termux.hpp>
#include <cstdio>
#include <string>

static int failures = 0;
#define CHECK(e) do { if (!(e)) { std::printf("FAIL %d: %s\n", __LINE__, #e); ++failures; } } while (0)

using sq::termux::Json;

int main() {
    // Shapes taken from real termux-api output.
    auto battery = Json::parse(R"({"health":"GOOD","percentage":78,"status":"DISCHARGING",
                                   "temperature":29.9,"current":-451000})");
    CHECK(battery.has_value());
    CHECK(battery->int_or("percentage") == 78);
    CHECK(battery->int_or("current") == -451000);
    CHECK(battery->string_or("absent", "dflt") == "dflt");

    auto wifi = Json::parse(R"({"mac_address":null,"ssid_hidden":false,"rssi":-52})");
    CHECK(wifi.has_value());
    CHECK((*wifi)["mac_address"].is_null());
    CHECK((*wifi)["ssid_hidden"].as_bool() == false);

    auto sensor = Json::parse(R"({"Accel":{"values":[0.31,-0.07,9.79]}})");
    CHECK(sensor.has_value());
    CHECK((*sensor)["Accel"]["values"].size() == 3);
    // Chaining through absent keys must yield null, not crash.
    CHECK((*sensor)["nope"]["also"][7].is_null());

    auto dialog = Json::parse(R"({"code":-1,"text":"a\nb \"q\" \u00e9\u4e2d"})");
    CHECK(dialog.has_value());
    CHECK(dialog->string_or("text").find("\xc3\xa9") != std::string::npos);
    CHECK(dialog->string_or("text").find("\xe4\xb8\xad") != std::string::npos);
    CHECK(dialog->string_or("text").find("\n") != std::string::npos);

    // Malformed input must be rejected outright, never half-accepted.
    for (const char* bad : {"", "{", "{\"a\":}", "[1,]", "tru", "{\"a\":1}junk"}) {
        if (Json::parse(bad).has_value()) { std::printf("FAIL accepted: %s\n", bad); ++failures; }
    }

    // Accessors never coerce across types.
    auto types = Json::parse(R"({"n":5,"s":"5"})");
    CHECK(!(*types)["n"].as_string().has_value());
    CHECK(!(*types)["s"].as_number().has_value());

    // Shell quoting is the injection surface: every argument passes through it.
    using sq::termux::detail::shell_quote;
    CHECK(shell_quote("it's") == R"('it'\''s')");
    CHECK(shell_quote("; rm -rf /") == "'; rm -rf /'");
    CHECK(shell_quote("$(whoami)") == "'$(whoami)'");

    // Off a device the API is absent, and that must be reported, not crash.
    if (!sq::termux::available()) {
        const auto probe = sq::termux::probe();
        CHECK(!probe.ok);
        CHECK(!probe.error.empty());
    }

    std::printf(failures == 0 ? "kit.termux json ok\n" : "kit.termux json FAILED\n");
    return failures == 0 ? 0 : 1;
}
