// Checks the reports and the mixer without a pad (run by scripts/build_dualsense.ps1).
#include <cstdio>
#include "mixer.h"
#include "report.h"

static int failed = 0;
#define CHECK(x) do { if (!(x)) { printf("FAILED line %d: %s\n", __LINE__, #x); ++failed; } } while (0)

int main() {
    const uint8_t off[EFFECT] = {5}, weapon[EFFECT] = {0x25, 0x24, 0, 3};
    uint8_t usb[USB_REPORT], bt[BT_REPORT];
    compose(usb, false, 0, off, weapon, ROUTE_KEEP);
    CHECK(usb[0] == 2 && usb[1] == 0x0c && usb[2] == 0); // no rumble, no light bits
    CHECK(!memcmp(usb + 11, weapon, EFFECT) && !memcmp(usb + 22, off, EFFECT)); // R2 first, then L2
    compose(bt, true, 1, off, weapon, ROUTE_KEEP);
    CHECK(bt[0] == 0x31 && bt[1] == 16 && bt[2] == 16 && !memcmp(bt + 3, usb + 1, 47));
    compose(usb, false, 0, off, off, ROUTE_SPEAKER);
    CHECK(usb[1] == 0xac && usb[8] == 0x30 && usb[6] > 0);
    compose(usb, false, 0, off, off, ROUTE_HEADSET);
    CHECK(usb[1] == 0x8c && usb[8] == 0);

    compose(usb, false, 0, off, off, ROUTE_KEEP, {200, 100, false});
    CHECK(usb[1] == 0x0e && usb[3] == 200 && usb[4] == 100 && usb[39] == 4);
    compose(usb, false, 0, off, off, ROUTE_KEEP, {200, 100, true});
    CHECK(usb[1] == 0x0f && usb[3] == 100 && usb[4] == 50 && usb[39] == 0);

    Mixer m;
    const int n = 4800;
    std::vector<float> out(n * 4);
    auto peak = [&](int ch) { float p = 0; for (int i = 0; i < n; ++i) p = std::max(p, std::fabs(out[i * 4 + ch])); return p; };
    Mixer::Voice v;
    v.pcm.assign(24000, 0.5f);
    v.tag = 7;
    m.play(std::move(v), 24000, 48000); // 1 s
    m.render(out.data(), n, 4, 48000);
    CHECK(out[1] == 0 && peak(1) > 0.49f && peak(0) == 0 && peak(2) == 0); // the lead, then the right channel only
    for (int i = 0; i < 9; ++i) m.render(out.data(), n, 4, 48000);
    CHECK(m.speaking());
    m.render(out.data(), n, 4, 48000);
    CHECK(!m.speaking()); // 1.06 s
    m.haptic(0, 1, 0.05, 0);
    m.render(out.data(), n, 4, 48000);
    CHECK(peak(2) > 0.3f && peak(3) > 0.3f && peak(1) == 0);
    CHECK(std::fabs(out[(n - 1) * 4 + 2]) < 0.01f); // it ends
    m.haptic(1, 1, 1, -1);
    for (int i = 0; i < 2; ++i) m.render(out.data(), n, 4, 48000);
    CHECK(peak(2) > 0.4f && peak(3) < 0.01f); // all on the left
    m.clear();
    m.render(out.data(), n, 4, 48000);
    CHECK(peak(2) < 0.01f);
    printf(failed ? "%d native checks failed\n" : "native checks passed\n", failed);
    return failed != 0;
}
