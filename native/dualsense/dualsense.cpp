// DualSensePad GDExtension (D-930): one Sony DualSense (or Edge), found by the
// serial number Godot gives for it. Adaptive triggers go by HID; speech for its
// speaker and haptics for its actuators go to its own USB audio device.
// Two worker threads do every device call: the game thread only leaves requests.
#ifndef NOMINMAX
#define NOMINMAX
#endif
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <setupapi.h>
extern "C" {
#include <hidsdi.h>
}
#include <mmdeviceapi.h>
#include <audioclient.h>
#include <propsys.h>
#include <propidl.h>
#include <atomic>
#include <string>
#include <thread>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/godot.hpp>
#include "mixer.h"
#include "report.h"
using namespace godot;

namespace {
const GUID CONTAINER = {0x8c7ed206, 0x3f8a, 0x4827, {0xb3, 0xab, 0xae, 0x9e, 0x1f, 0xae, 0xfc, 0x6c}};
const DEVPROPKEY DEV_CONTAINER = {CONTAINER, 2};
const PROPERTYKEY MM_CONTAINER = {CONTAINER, 2};

template <class T> struct Com {
    T *p = nullptr;
    ~Com() { reset(); }
    void reset() { if (p) p->Release(); p = nullptr; }
    T **put() { reset(); return &p; }
    T *operator->() const { return p; }
    explicit operator bool() const { return p != nullptr; }
};

// Letters and digits only, lower case: "14-3A-..", "143a.." compare equal.
std::string plain(const std::string &s) {
    std::string out;
    for (char c : s)
        if (isalnum((unsigned char)c)) out += char(tolower((unsigned char)c));
    return out;
}

struct Hid {
    HANDLE handle = INVALID_HANDLE_VALUE;
    DWORD length = 0;
    GUID container{};
    unsigned sequence = 0;
    bool old_firmware = false;

    bool ok() const { return handle != INVALID_HANDLE_VALUE; }
    void close() {
        if (ok()) CloseHandle(handle);
        handle = INVALID_HANDLE_VALUE;
    }
    ~Hid() { close(); }

    // The pad's Bluetooth address, as SDL's serial number: feature report 9.
    static std::string serial_of(HANDLE h) {
        uint8_t buf[64] = {9};
        if (!HidD_GetFeature(h, buf, sizeof(buf))) return "";
        char text[13];
        snprintf(text, sizeof(text), "%02x%02x%02x%02x%02x%02x", buf[6], buf[5], buf[4], buf[3], buf[2], buf[1]);
        return text;
    }

    bool connect(const std::string &serial) {
        GUID guid;
        HidD_GetHidGuid(&guid);
        HDEVINFO list = SetupDiGetClassDevsW(&guid, nullptr, nullptr, DIGCF_DEVICEINTERFACE | DIGCF_PRESENT);
        if (list == INVALID_HANDLE_VALUE) return false;
        SP_DEVICE_INTERFACE_DATA iface = {sizeof(iface)};
        for (DWORD i = 0; !ok() && SetupDiEnumDeviceInterfaces(list, nullptr, &guid, i, &iface); ++i) {
            DWORD bytes = 0;
            SetupDiGetDeviceInterfaceDetailW(list, &iface, nullptr, 0, &bytes, nullptr);
            if (!bytes) continue;
            std::vector<BYTE> storage(bytes);
            auto detail = reinterpret_cast<SP_DEVICE_INTERFACE_DETAIL_DATA_W *>(storage.data());
            detail->cbSize = sizeof(*detail);
            SP_DEVINFO_DATA info = {sizeof(info)};
            if (!SetupDiGetDeviceInterfaceDetailW(list, &iface, detail, bytes, nullptr, &info)) continue;
            std::wstring path = detail->DevicePath;
            for (wchar_t &c : path) c = towlower(c);
            if (path.find(L"vid_054c") == path.npos && path.find(L"vid&0002054c") == path.npos) continue;
            HANDLE h = CreateFileW(detail->DevicePath, GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE,
                                   nullptr, OPEN_EXISTING, FILE_FLAG_OVERLAPPED, nullptr);
            if (h == INVALID_HANDLE_VALUE) continue;
            HIDD_ATTRIBUTES attr = {sizeof(attr)};
            PHIDP_PREPARSED_DATA data = nullptr;
            HIDP_CAPS caps{};
            if (HidD_GetAttributes(h, &attr) && attr.VendorID == 0x054c &&
                (attr.ProductID == 0x0ce6 || attr.ProductID == 0x0df2) && HidD_GetPreparsedData(h, &data)) {
                HidP_GetCaps(data, &caps);
                HidD_FreePreparsedData(data);
            }
            // Bluetooth declares its longest report (547): it still takes the 78 byte one.
            bool gamepad = caps.UsagePage == 1 && caps.Usage == 5 && caps.OutputReportByteLength >= USB_REPORT;
            if (!gamepad || serial_of(h) != serial) {
                CloseHandle(h);
                continue;
            }
            handle = h;
            length = caps.OutputReportByteLength == USB_REPORT ? USB_REPORT : BT_REPORT;
            uint8_t firmware[64] = {0x20};
            old_firmware = HidD_GetFeature(h, firmware, sizeof(firmware)) && (firmware[44] | firmware[45] << 8) < 0x0224;
            DEVPROPTYPE type = 0;
            container = {};
            SetupDiGetDevicePropertyW(list, &info, &DEV_CONTAINER, &type, reinterpret_cast<BYTE *>(&container),
                                      sizeof(container), nullptr, 0);
        }
        SetupDiDestroyDeviceInfoList(list);
        return ok();
    }

    bool send(const uint8_t *l2, const uint8_t *r2, Route route, Motors motors = {}) {
        uint8_t report[BT_REPORT];
        motors.old_firmware = old_firmware;
        compose(report, length == BT_REPORT, sequence++, l2, r2, route, motors);
        OVERLAPPED op{};
        op.hEvent = CreateEventW(nullptr, TRUE, FALSE, nullptr);
        if (!op.hEvent) return false;
        DWORD written = 0;
        BOOL done = WriteFile(handle, report, length, &written, &op);
        if (!done && GetLastError() == ERROR_IO_PENDING) {
            if (WaitForSingleObject(op.hEvent, 100) != WAIT_OBJECT_0) CancelIoEx(handle, &op);
            done = GetOverlappedResult(handle, &op, &written, TRUE);
        }
        CloseHandle(op.hEvent);
        return done != FALSE;
    }
};

// The pad's own playback device, open while it is in use.
struct Output {
    Com<IAudioClient> client;
    Com<IAudioRenderClient> render;
    HANDLE ready = CreateEventW(nullptr, FALSE, FALSE, nullptr);
    UINT32 size = 0;
    int channels = 0;
    double rate = 48000;

    ~Output() { close(); CloseHandle(ready); }
    void close() {
        if (client) client->Stop();
        render.reset();
        client.reset();
    }
    bool open(const GUID &container) {
        Com<IMMDeviceEnumerator> all;
        Com<IMMDeviceCollection> list;
        if (FAILED(CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL, IID_PPV_ARGS(all.put()))) ||
            FAILED(all->EnumAudioEndpoints(eRender, DEVICE_STATE_ACTIVE, list.put()))) return false;
        UINT count = 0;
        list->GetCount(&count);
        for (UINT i = 0; i < count; ++i) {
            Com<IMMDevice> device;
            Com<IPropertyStore> props;
            if (FAILED(list->Item(i, device.put())) || FAILED(device->OpenPropertyStore(STGM_READ, props.put()))) continue;
            PROPVARIANT v;
            PropVariantInit(&v);
            bool ours = SUCCEEDED(props->GetValue(MM_CONTAINER, &v)) && v.vt == VT_CLSID && v.puuid && *v.puuid == container;
            PropVariantClear(&v);
            if (ours) return start(device.p);
        }
        return false;
    }
    bool start(IMMDevice *device) {
        if (FAILED(device->Activate(__uuidof(IAudioClient), CLSCTX_ALL, nullptr, reinterpret_cast<void **>(client.put())))) return false;
        WAVEFORMATEX *mix = nullptr;
        if (FAILED(client->GetMixFormat(&mix))) { close(); return false; }
        channels = mix->nChannels;
        rate = mix->nSamplesPerSec;
        bool ok = mix->wBitsPerSample == 32 && // the shared mode's format is always floats
            SUCCEEDED(client->Initialize(AUDCLNT_SHAREMODE_SHARED, AUDCLNT_STREAMFLAGS_EVENTCALLBACK, 200000, 0, mix, nullptr));
        CoTaskMemFree(mix);
        ok = ok && SUCCEEDED(client->SetEventHandle(ready)) && SUCCEEDED(client->GetBufferSize(&size)) &&
            SUCCEEDED(client->GetService(IID_PPV_ARGS(render.put()))) && SUCCEEDED(client->Start());
        if (!ok) close();
        return ok;
    }
    bool fill(Mixer &mixer) {
        UINT32 queued = 0;
        BYTE *to = nullptr;
        if (FAILED(client->GetCurrentPadding(&queued))) return false;
        UINT32 room = size - queued;
        if (!room) return true;
        if (FAILED(render->GetBuffer(room, &to))) return false;
        mixer.render(reinterpret_cast<float *>(to), int(room), channels, rate);
        return SUCCEEDED(render->ReleaseBuffer(room, 0));
    }
};
}

class DualSensePad : public RefCounted {
    GDCLASS(DualSensePad, RefCounted)
    static constexpr uint8_t RELEASED = 0x05;

    std::mutex lock; // the requests below, and `container`
    uint8_t l2[EFFECT] = {RELEASED}, r2[EFFECT] = {RELEASED};
    Motors motors;
    ULONGLONG motors_until = 0;
    GUID container{};
    std::string serial;
    std::atomic<bool> quit{false}, active{false}, linked{false}, wired{false}, sound{false}, feels{false};
    std::atomic<double> rate{48000};
    HANDLE wake = CreateEventW(nullptr, FALSE, FALSE, nullptr);
    HANDLE wake_audio = CreateEventW(nullptr, FALSE, FALSE, nullptr);
    std::thread hid_thread, audio_thread;
    Mixer mixer;

    void run_hid() {
        Hid pad;
        bool routed = false;
        const uint8_t off[EFFECT] = {RELEASED};
        for (;;) {
            bool leaving = quit;
            if (!active || leaving) {
                if (pad.ok()) pad.send(off, off, routed ? ROUTE_HEADSET : ROUTE_KEEP);
                routed = false;
                linked = false;
                pad.close();
                if (leaving) return;
                WaitForSingleObject(wake, INFINITE);
                continue;
            }
            if (!pad.ok() && pad.connect(serial)) {
                { std::lock_guard<std::mutex> guard(lock); container = pad.container; }
                wired = pad.length == USB_REPORT;
                linked = true;
                SetEvent(wake_audio);
            }
            if (pad.ok()) {
                uint8_t l[EFFECT], r[EFFECT];
                Motors shake;
                {
                    std::lock_guard<std::mutex> guard(lock);
                    memcpy(l, l2, EFFECT);
                    memcpy(r, r2, EFFECT);
                    if (GetTickCount64() < motors_until) shake = motors;
                }
                bool speak = sound && mixer.speaking();
                if (!pad.send(l, r, speak ? ROUTE_SPEAKER : routed ? ROUTE_HEADSET : ROUTE_KEEP, shake)) {
                    pad.close();
                    linked = false;
                }
                routed = speak;
            }
            // Requests wake it; otherwise it looks again for the end of a voice, or for a lost pad.
            WaitForSingleObject(wake, !pad.ok() ? 2000 : routed ? 60 : 1000);
        }
    }
    void run_audio() {
        CoInitializeEx(nullptr, COINIT_MULTITHREADED);
        {
            Output out;
            while (!quit) {
                if (!active || !linked || !wired) {
                    sound = feels = false;
                    out.close();
                    mixer.clear();
                    WaitForSingleObject(wake_audio, active ? 1000 : INFINITE);
                    continue;
                }
                if (!out.client) {
                    GUID want;
                    { std::lock_guard<std::mutex> guard(lock); want = container; }
                    if (!out.open(want)) {
                        WaitForSingleObject(wake_audio, 3000);
                        continue;
                    }
                    rate = out.rate;
                    feels = out.channels >= 4;
                    sound = true;
                }
                WaitForSingleObject(out.ready, 100);
                if (!out.fill(mixer)) {
                    sound = feels = false;
                    out.close();
                }
            }
            sound = feels = false;
        }
        CoUninitialize();
    }
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("open", "serial"), &DualSensePad::open);
        ClassDB::bind_method(D_METHOD("set_active", "on"), &DualSensePad::set_active);
        ClassDB::bind_method(D_METHOD("set_triggers", "l2", "r2"), &DualSensePad::set_triggers);
        ClassDB::bind_method(D_METHOD("play", "frames", "rate", "gain", "tag"), &DualSensePad::play);
        ClassDB::bind_method(D_METHOD("stop", "tag"), &DualSensePad::stop);
        ClassDB::bind_method(D_METHOD("haptic", "weak", "strong", "seconds", "pan"), &DualSensePad::haptic);
        ClassDB::bind_method(D_METHOD("motors_on", "weak", "strong", "seconds"), &DualSensePad::motors_on);
        ClassDB::bind_method(D_METHOD("is_linked"), &DualSensePad::is_linked);
        ClassDB::bind_method(D_METHOD("has_speaker"), &DualSensePad::has_speaker);
        ClassDB::bind_method(D_METHOD("has_haptics"), &DualSensePad::has_haptics);
    }
public:
    // Once per object: which pad this is. Nothing is touched until set_active(true).
    void open(const String &of) {
        if (hid_thread.joinable()) return;
        serial = plain(of.utf8().get_data());
        hid_thread = std::thread(&DualSensePad::run_hid, this);
        audio_thread = std::thread(&DualSensePad::run_audio, this);
    }
    void set_active(bool on) {
        if (active.exchange(on) == on) return;
        SetEvent(wake);
        SetEvent(wake_audio);
    }
    // Each an effect's 11 bytes (core/dualsense.gd makes them); shorter ones are padded.
    void set_triggers(const PackedByteArray &l, const PackedByteArray &r) {
        uint8_t nl[EFFECT] = {RELEASED}, nr[EFFECT] = {RELEASED};
        memcpy(nl, l.ptr(), size_t(std::min<int64_t>(l.size(), EFFECT)));
        memcpy(nr, r.ptr(), size_t(std::min<int64_t>(r.size(), EFFECT)));
        {
            std::lock_guard<std::mutex> guard(lock);
            if (!memcmp(nl, l2, EFFECT) && !memcmp(nr, r2, EFFECT)) return;
            memcpy(l2, nl, EFFECT);
            memcpy(r2, nr, EFFECT);
        }
        SetEvent(wake);
    }
    bool play(const PackedVector2Array &frames, double from_rate, double gain, int64_t tag) {
        if (!sound || frames.is_empty() || from_rate < 8000 || from_rate > 192000) return false;
        Mixer::Voice v;
        v.pcm.resize(size_t(frames.size()));
        const Vector2 *src = frames.ptr();
        for (size_t i = 0; i < v.pcm.size(); ++i) v.pcm[i] = float(src[i].x + src[i].y) * 0.5f;
        v.gain = float(std::clamp(gain, 0.0, 4.0));
        v.tag = tag;
        mixer.play(std::move(v), from_rate, rate);
        SetEvent(wake);
        return true;
    }
    void stop(int64_t tag) { mixer.stop(tag); } // 0: every voice
    bool haptic(double weak, double strong, double seconds, double pan) {
        if (!feels) return false;
        mixer.haptic(float(weak), float(strong), seconds, float(pan));
        return true;
    }
    // Godot shakes the pad's motors now: the reports sent meanwhile keep it going.
    void motors_on(double weak, double strong, double seconds) {
        std::lock_guard<std::mutex> guard(lock);
        motors.weak = uint8_t(std::clamp(weak, 0.0, 1.0) * 255.0);
        motors.strong = uint8_t(std::clamp(strong, 0.0, 1.0) * 255.0);
        motors_until = GetTickCount64() + ULONGLONG(std::clamp(seconds, 0.0, 5.0) * 1000.0);
    }
    bool is_linked() const { return linked; }
    bool has_speaker() const { return sound; }
    bool has_haptics() const { return feels; }
    ~DualSensePad() {
        quit = true;
        SetEvent(wake);
        SetEvent(wake_audio);
        if (hid_thread.joinable()) hid_thread.join();
        if (audio_thread.joinable()) audio_thread.join();
        CloseHandle(wake);
        CloseHandle(wake_audio);
    }
};

extern "C" __declspec(dllexport) GDExtensionBool dualsense_init(
        GDExtensionInterfaceGetProcAddress proc, GDExtensionClassLibraryPtr lib, GDExtensionInitialization *init) {
    GDExtensionBinding::InitObject obj(proc, lib, init);
    obj.register_initializer([](ModuleInitializationLevel level) {
        if (level == MODULE_INITIALIZATION_LEVEL_SCENE) GDREGISTER_CLASS(DualSensePad);
    });
    obj.register_terminator([](ModuleInitializationLevel) {});
    obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return obj.init();
}
