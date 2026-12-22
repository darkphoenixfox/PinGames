#pragma once
// What the pad's audio device plays (D-930): voices for the speaker (channel
// 2, the right one) and two sines for the haptic actuators (channels 3 and 4).
// No Windows calls here, so test_native.cpp can check it.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <mutex>
#include <vector>

struct Mixer {
    struct Voice {
        std::vector<float> pcm;
        double pos = 0, step = 1;
        float gain = 1;
        int64_t tag = 0;
    };
    static constexpr double LEAD = 0.06; // s of silence first: the pad is still opening its speaker
    static constexpr size_t MAX_VOICES = 6;
    static constexpr float LOW_HZ = 62.0f, HIGH_HZ = 175.0f;
    static constexpr float LOW_GAIN = 0.35f, HIGH_GAIN = 0.6f; // about as strong as the same rumble (measured)

    std::mutex lock;
    std::vector<Voice> voices;
    float weak = 0, strong = 0, pan = 0;
    double left_s = 0;                       // s of the haptic event left
    float low_now = 0, high_now = 0, pan_now = 0; // smoothed
    double low_phase = 0, high_phase = 0;

    void play(Voice &&v, double rate, double device_rate) {
        std::lock_guard<std::mutex> guard(lock);
        v.step = rate / device_rate;
        v.pos = -LEAD * rate;
        if (voices.size() >= MAX_VOICES) voices.erase(voices.begin());
        voices.push_back(std::move(v));
    }
    void stop(int64_t tag) {
        std::lock_guard<std::mutex> guard(lock);
        voices.erase(std::remove_if(voices.begin(), voices.end(),
            [tag](const Voice &v) { return tag == 0 || v.tag == tag; }), voices.end());
    }
    // A new event replaces the last one, as a rumble motor's does.
    void haptic(float w, float s, double seconds, float p) {
        std::lock_guard<std::mutex> guard(lock);
        weak = std::clamp(w, 0.0f, 1.0f);
        strong = std::clamp(s, 0.0f, 1.0f);
        pan = std::clamp(p, -1.0f, 1.0f);
        left_s = std::clamp(seconds, 0.0, 5.0);
    }
    void clear() {
        std::lock_guard<std::mutex> guard(lock);
        voices.clear();
        left_s = 0;
        low_now = high_now = 0;
    }
    bool speaking() {
        std::lock_guard<std::mutex> guard(lock);
        return !voices.empty();
    }
    // Interleaved floats, `channels` wide.
    void render(float *out, int frames, int channels, double rate) {
        std::lock_guard<std::mutex> guard(lock);
        const double tau = 6.283185307179586;
        const float ease = float(1.0 - std::exp(-1.0 / (0.006 * rate))); // 6 ms: no clicks
        for (int i = 0; i < frames; ++i) {
            float *f = out + size_t(i) * channels;
            std::fill(f, f + channels, 0.0f);
            float speech = 0;
            for (Voice &v : voices) {
                if (v.pos >= 0) {
                    size_t a = size_t(v.pos);
                    if (a < v.pcm.size()) {
                        float s0 = v.pcm[a], s1 = v.pcm[std::min(a + 1, v.pcm.size() - 1)];
                        speech += (s0 + (s1 - s0) * float(v.pos - double(a))) * v.gain;
                    }
                }
                v.pos += v.step;
            }
            if (channels > 1) f[1] = std::clamp(speech, -1.0f, 1.0f);
            else f[0] = std::clamp(speech, -1.0f, 1.0f);
            bool on = left_s > 0;
            left_s -= 1.0 / rate;
            low_now += ((on ? strong : 0.0f) - low_now) * ease;
            high_now += ((on ? weak : 0.0f) - high_now) * ease;
            pan_now += (pan - pan_now) * ease;
            low_phase = std::fmod(low_phase + tau * LOW_HZ / rate, tau);
            high_phase = std::fmod(high_phase + tau * HIGH_HZ / rate, tau);
            if (channels >= 4) {
                float h = std::clamp(LOW_GAIN * low_now * float(std::sin(low_phase)) + HIGH_GAIN * high_now * float(std::sin(high_phase)), -1.0f, 1.0f);
                f[2] = h * std::min(1.0f, 1.0f - pan_now);
                f[3] = h * std::min(1.0f, 1.0f + pan_now);
            }
        }
        voices.erase(std::remove_if(voices.begin(), voices.end(),
            [](const Voice &v) { return v.pos >= double(v.pcm.size()); }), voices.end());
    }
};
