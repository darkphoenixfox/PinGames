// Checks the engine voices without Godot (run by scripts/build_enginesound.ps1).
// `enginesound_test <folder>` also writes a WAV of each engine: idle, a rev,
// flat out in L, the limiter, the change to H, lifting off, braking.
#include <chrono>
#include <cstdio>
#include "voice.h"
using namespace enginesound;

static int failed = 0;
#define CHECK(x, who) do { if (!(x)) { printf("FAILED line %d (%s): %s\n", __LINE__, who, #x); ++failed; } } while (0)

static void wav(const std::string &path, const std::vector<float> &x) {
    FILE *f = fopen(path.c_str(), "wb");
    if (!f) { printf("cannot write %s\n", path.c_str()); ++failed; return; }
    const uint32_t bytes = uint32_t(x.size() * 2), riff = 36 + bytes, sixteen = 16, rate = fo::RATE, per_s = rate * 4;
    const uint16_t pcm = 1, two = 2, four = 4, bits = 16;
    fwrite("RIFF", 1, 4, f); fwrite(&riff, 4, 1, f); fwrite("WAVEfmt ", 1, 8, f); fwrite(&sixteen, 4, 1, f);
    fwrite(&pcm, 2, 1, f); fwrite(&two, 2, 1, f); fwrite(&rate, 4, 1, f); fwrite(&per_s, 4, 1, f);
    fwrite(&four, 2, 1, f); fwrite(&bits, 2, 1, f); fwrite("data", 1, 4, f); fwrite(&bytes, 4, 1, f);
    for (float v : x) { const int16_t s = int16_t(std::lround(std::clamp(v, -1.f, 1.f) * 32767)); fwrite(&s, 2, 1, f); }
    fclose(f);
}

int main(int argc, char **argv) {
    for (int i = 0; i < int(specs().size()); ++i) {
        const auto &s = specs()[i];
        const char *who = s.name.c_str();
        const auto t0 = std::chrono::steady_clock::now();
        built(i);
        const auto t1 = std::chrono::steady_clock::now();
        Voice v(i);
        Controls c;
        std::vector<float> all;
        double worst = 0;
        // Plays like the game: new controls 60 times a second. Returns the loudness.
        auto run = [&](double seconds, double from, double to, double gas, bool limiter = false) {
            double sum = 0;
            const int steps = int(seconds * 60), n = fo::RATE / 60;
            std::vector<float> buf(n * 2);
            c.limiter = limiter;
            for (int k = 0; k < steps; ++k) {
                c.rpm = s.idle + (s.redline - s.idle) * (from + (to - from) * k / steps);
                c.throttle = gas;
                const auto a = std::chrono::steady_clock::now();
                v.render(c, buf.data(), n);
                worst = std::max(worst, std::chrono::duration<double>(std::chrono::steady_clock::now() - a).count() * 60);
                for (float x : buf) { CHECK(std::isfinite(x) && std::fabs(x) <= 1.0f, who); sum += double(x) * x; }
                all.insert(all.end(), buf.begin(), buf.end());
            }
            return std::sqrt(sum / (steps * n * 2));
        };
        const auto t2 = std::chrono::steady_clock::now();
        const double idle = run(2, 0, 0, 0);
        CHECK(std::fabs(v.rpm() - s.idle) < 0.15 * s.idle, who);
        run(0.6, 0, 0.8, 1); run(1.0, 0.8, 0, 0);
        run(3, 0, 1, 1);
        const double flat = run(1, 1, 1, 1);
        CHECK(std::fabs(v.rpm() - s.redline) < 0.04 * s.redline, who);
        const double lim = run(1, 1, 1, 1, true);
        c.cut = 0.09;
        run(3, 0.52, 0.83, 1);
        run(1.5, 0.83, 0.3, 0); run(1, 0.3, 0, 0); run(1, 0, 0, 0);
        const double load = std::chrono::duration<double>(std::chrono::steady_clock::now() - t2).count() / (double(all.size()) / 2 / fo::RATE);
        CHECK(idle > 0.005 && flat > 0.05 && lim > 0.03, who);
        printf("%2d %-22s rms idle %.3f flat %.3f limiter %.3f   build %3.0f ms   load %.1f %% of a core (worst 1/60 s: %.0f %%)\n", i, who, idle, flat, lim,
               std::chrono::duration<double>(t1 - t0).count() * 1000, load * 100, worst * 100);
        if (argc > 1) { char name[16]; snprintf(name, sizeof name, "/%02d ", i); wav(argv[1] + std::string(name) + s.name + ".wav", all); }
    }
    printf(failed ? "%d checks FAILED\n" : "enginesound: all checks passed\n", failed);
    return failed ? 1 : 0;
}
