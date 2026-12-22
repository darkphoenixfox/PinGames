#pragma once
// The DualSense's output report (D-930): the two triggers' effects and where
// the pad's sound goes. The light is Godot's (SDL's). A report with the rumble
// bits clear hands the actuators to the pad's audio channels 3 and 4, and so
// ends any rumble: while Godot rumbles, `motors` repeats its values here.
// Layout from Linux hid-playstation; see also assets/CREDITS.md.
#include <cstdint>
#include <cstring>

struct Motors {
    uint8_t weak = 0, strong = 0;
    bool old_firmware = false; // before 2.24
};
enum Route { ROUTE_KEEP, ROUTE_SPEAKER, ROUTE_HEADSET };
constexpr int USB_REPORT = 48, BT_REPORT = 78, EFFECT = 11;

inline void compose(uint8_t *out, bool wireless, unsigned sequence, const uint8_t *l2, const uint8_t *r2, Route route,
                    Motors motors = {}) {
    memset(out, 0, wireless ? BT_REPORT : USB_REPORT);
    out[0] = wireless ? 0x31 : 0x02;
    if (wireless) {
        out[1] = uint8_t((sequence & 15) << 4);
        out[2] = 0x10;
    }
    uint8_t *body = out + (wireless ? 3 : 1);
    body[0] = 0x0c; // both triggers' effects
    if (!wireless && route == ROUTE_SPEAKER) {
        body[0] |= 0xa0;  // speaker volume and audio path
        body[5] = 100;    // speaker volume
        body[7] = 0x30;   // the right audio channel to the built-in speaker
    } else if (!wireless && route == ROUTE_HEADSET) {
        body[0] |= 0x80;  // audio path back to the headset socket
    }
    if (motors.weak || motors.strong) {   // as SDL's hidapi driver does it
        body[0] |= 0x02;
        if (motors.old_firmware) body[0] |= 0x01;
        else body[38] |= 0x04;
        body[2] = motors.old_firmware ? motors.weak >> 1 : motors.weak;
        body[3] = motors.old_firmware ? motors.strong >> 1 : motors.strong;
    }
    memcpy(body + 10, r2, EFFECT);
    memcpy(body + 21, l2, EFFECT);
    if (wireless) {
        uint32_t crc = 0xffffffffu;
        for (int i = -1; i < BT_REPORT - 4; ++i) {
            crc ^= i < 0 ? 0xa2 : out[i];
            for (int bit = 0; bit < 8; ++bit)
                crc = (crc >> 1) ^ ((crc & 1) ? 0xedb88320u : 0);
        }
        crc = ~crc;
        memcpy(out + BT_REPORT - 4, &crc, 4);
    }
}
