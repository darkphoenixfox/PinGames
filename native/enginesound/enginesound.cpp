// EngineSound GDExtension (D-932): an AudioStream that simulates a car engine
// while it plays, on Godot's sound thread. The game sets the revs and the
// throttle; pitch, burble and pops come out of the physics (firing_order.h).
#include <godot_cpp/classes/audio_frame.hpp>
#include <godot_cpp/classes/audio_stream.hpp>
#include <godot_cpp/classes/audio_stream_playback_resampled.hpp>
#include <godot_cpp/godot.hpp>
#include "voice.h"
using namespace godot;
using namespace enginesound;

class EngineSound : public AudioStream {
    GDCLASS(EngineSound, AudioStream)
    int engine = 0;

protected:
    static void _bind_methods();

public:
    // Shared with the playbacks as plain C++: one that held this object would
    // crash at quit, as Godot frees it after this extension has shut down.
    const std::shared_ptr<Controls> controls = std::make_shared<Controls>();

    static PackedStringArray engine_names() {
        PackedStringArray out;
        for (const auto &s : specs()) out.push_back(String::utf8(s.name.c_str()));
        return out;
    }
    // Which engine: before it plays (a playing voice keeps its own).
    void set_engine(int index) {
        ERR_FAIL_INDEX(index, int(specs().size()));
        engine = index;
        built(index);
        controls->rpm = specs()[index].idle;
    }
    int get_engine() const { return engine; }
    double get_idle() const { return specs()[engine].idle; }
    double get_redline() const { return specs()[engine].redline; }
    // Every frame: the crank's speed, and the pedal from 0 to 1.
    void drive(double rpm, double throttle) {
        const auto &s = specs()[engine];
        controls->rpm = std::isfinite(rpm) ? std::clamp(rpm, s.idle * 0.5, s.redline * 1.1) : s.idle;
        controls->throttle = std::isfinite(throttle) ? std::clamp(throttle, 0.0, 1.0) : 0.0;
    }
    void set_limiter(bool on) { controls->limiter = on; }
    void cut(double seconds) { controls->cut = std::clamp(seconds, 0.0, 1.0); }
    void set_mic(int mic) { controls->mic = std::clamp(mic, 0, 2); }

    Ref<AudioStreamPlayback> _instantiate_playback() const override;
    String _get_stream_name() const override { return "EngineSound"; }
    double _get_length() const override { return 0.0; }
    bool _is_monophonic() const override { return false; }
};

class EngineSoundPlayback : public AudioStreamPlaybackResampled {
    GDCLASS(EngineSoundPlayback, AudioStreamPlaybackResampled)
    std::shared_ptr<Controls> controls;
    std::unique_ptr<Voice> voice;
    std::atomic<bool> playing{false};

protected:
    static void _bind_methods() {}

public:
    void setup(int engine, const std::shared_ptr<Controls> &from) {
        controls = from;
        voice = std::make_unique<Voice>(engine);
    }
    void _start(double) override {
        begin_resample();
        playing = true;
    }
    void _stop() override { playing = false; }
    bool _is_playing() const override { return playing; }
    int32_t _get_loop_count() const override { return 0; }
    double _get_playback_position() const override { return 0.0; }
    void _seek(double) override {}
    float _get_stream_sampling_rate() const override { return float(fo::RATE); }
    int32_t _mix_resampled(AudioFrame *out, int32_t frames) override {
        static_assert(sizeof(AudioFrame) == 2 * sizeof(float), "AudioFrame is left and right");
        if (!voice) return 0;
        voice->render(*controls, &out->left, frames);
        return frames;
    }
};

Ref<AudioStreamPlayback> EngineSound::_instantiate_playback() const {
    Ref<EngineSoundPlayback> p;
    p.instantiate();
    p->setup(engine, controls);
    return p;
}

void EngineSound::_bind_methods() {
    ClassDB::bind_static_method("EngineSound", D_METHOD("engine_names"), &EngineSound::engine_names);
    ClassDB::bind_method(D_METHOD("set_engine", "index"), &EngineSound::set_engine);
    ClassDB::bind_method(D_METHOD("get_engine"), &EngineSound::get_engine);
    ClassDB::bind_method(D_METHOD("get_idle"), &EngineSound::get_idle);
    ClassDB::bind_method(D_METHOD("get_redline"), &EngineSound::get_redline);
    ClassDB::bind_method(D_METHOD("drive", "rpm", "throttle"), &EngineSound::drive);
    ClassDB::bind_method(D_METHOD("set_limiter", "on"), &EngineSound::set_limiter);
    ClassDB::bind_method(D_METHOD("cut", "seconds"), &EngineSound::cut);
    ClassDB::bind_method(D_METHOD("set_mic", "mic"), &EngineSound::set_mic);
}

extern "C" __declspec(dllexport) GDExtensionBool enginesound_init(
        GDExtensionInterfaceGetProcAddress proc, GDExtensionClassLibraryPtr lib, GDExtensionInitialization *init) {
    GDExtensionBinding::InitObject obj(proc, lib, init);
    obj.register_initializer([](ModuleInitializationLevel level) {
        if (level != MODULE_INITIALIZATION_LEVEL_SCENE) return;
        GDREGISTER_CLASS(EngineSound);
        GDREGISTER_INTERNAL_CLASS(EngineSoundPlayback);
    });
    obj.register_terminator([](ModuleInitializationLevel) {});
    obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return obj.init();
}
