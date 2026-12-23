// One car's engine as the game hears it (D-932): Firing Order's simulation held
// at the revs the game asks for. No Godot in here, so test_native.cpp can run it.
#pragma once
#include <memory>
#include <mutex>
#include "firing_order.h"

namespace enginesound {
namespace fo = firing_order;

// What the game last asked for. Written by the game, read by the sound thread.
struct Controls {
    std::atomic<double> rpm{0}, throttle{0}, cut{0}; // cut: seconds without spark, taken once
    std::atomic<bool> limiter{false};
    std::atomic<int> mic{0};
};

inline const std::vector<fo::EngineSpec> &specs() {
    static const std::vector<fo::EngineSpec> list = fo::makeEngines();
    return list;
}

// Setting an engine's levels takes a run on a virtual dyno, so each is built once and copied.
inline fo::Engine built(int index) {
    static std::mutex lock;
    static std::vector<std::unique_ptr<fo::Engine>> cache(specs().size());
    std::lock_guard<std::mutex> guard(lock);
    if (!cache[index]) cache[index] = std::make_unique<fo::Engine>(specs()[index]);
    return *cache[index];
}

class Voice {
    static constexpr int BLOCK = 128; // frames between two looks at the controls
    static constexpr double LIMITER_HZ = 14, LIMITER_DIP = 0.05;
    fo::Engine engine;
    fo::Studio studio;
    double beat = 0, cut = 0;

public:
    explicit Voice(int index) : engine(built(index)) { studio.volume = 1.0; }
    double rpm() const { return engine.rpm(); }

    void render(Controls &c, float *stereo, int frames) {
#ifdef HAS_SSE
        const unsigned csr = _mm_getcsr(); // the thread is Godot's: put its rounding back after
#endif
        fo::flushDenormals();
        studio.mic = c.mic.load();
        engine.setThrottle(c.throttle);
        cut = std::max(cut, c.cut.exchange(0));
        while (frames > 0) {
            const int n = std::min(frames, BLOCK);
            const double dt = double(n) / fo::RATE;
            beat = c.limiter ? std::fmod(beat + dt * LIMITER_HZ, 1.0) : 0.99; // starts with a cut
            const bool limited = c.limiter && beat < 0.5;
            engine.cutIgnition(limited || cut > 0);
            engine.govern(c.rpm * (limited ? 1 - LIMITER_DIP : 1));
            cut = std::max(0.0, cut - dt);
            studio.render(engine, stereo, n);
            stereo += 2 * n;
            frames -= n;
        }
#ifdef HAS_SSE
        _mm_setcsr(csr);
#endif
    }
};
} // namespace enginesound
