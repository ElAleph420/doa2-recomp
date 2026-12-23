// Compara el traductor de VU1 con el interprete en programas aleatorios. No usa nada del juego.
#include "runtime/gs/gs_frontend.h"
#include "runtime/ps2_memory.h"
#include "runtime/ps2_vu1.h"

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <random>
#include <vector>
#include <xmmintrin.h>

static std::vector<uint8_t> *g_packets;

// Sustituyen a las del runtime: solo interesa que paquetes salen.
void GS::processGIFPacket(const uint8_t *data, uint32_t size) { g_packets->insert(g_packets->end(), data, data + size); }
void PS2Memory::submitGifPacket(GifPathId, const uint8_t *, uint32_t, bool, bool) {}

static void selectJit(bool enabled)
{
#ifdef _WIN32
    _putenv_s("PS2X_VU_JIT", enabled ? "1" : "0");
#else
    setenv("PS2X_VU_JIT", enabled ? "1" : "0", 1);
#endif
}

struct Generator
{
    std::mt19937 rng;
    uint32_t pick(uint32_t n) { return rng() % n; }

    uint32_t upper()
    {
        const uint32_t fields = pick(16) << 21 | pick(32) << 16 | pick(32) << 11;
        const uint32_t kind = pick(10);
        if (kind == 0)
            return 0x000002FFu; // NOP
        if (kind < 6)
            return fields | pick(32) << 6 | pick(0x30);
        static const uint8_t special[] = {0, 5, 10, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 27, 28, 29, 30, 31, 31, 31, 32, 33, 34,
                                          35, 36, 37, 38, 39, 40, 41, 42, 44, 45, 46};
        const uint32_t op = special[pick(sizeof(special))];
        return fields | (op >> 2) << 6 | 0x3C | (op & 3);
    }

    uint32_t lower()
    {
        const uint32_t dest = pick(16) << 21;
        const uint32_t vfT = pick(32) << 16, vfS = pick(32) << 11;
        const uint32_t viT = pick(16) << 16, viS = pick(16) << 11;
        const uint32_t imm = pick(0x800);
        auto special = [](uint32_t op) { return 0x80000000u | (op >> 2) << 6 | 0x3C | (op & 3); };
        switch (pick(27))
        {
        case 0: return 0x00u << 25 | dest | vfT | viS | imm;
        case 1: return 0x01u << 25 | dest | viT | vfS | imm;
        case 2: return 0x04u << 25 | 1u << (21 + pick(4)) | viT | viS | imm;
        case 3: return 0x05u << 25 | dest | viT | viS | imm;
        case 4: return 0x08u << 25 | dest | viT | viS | imm;
        case 5: return 0x09u << 25 | dest | viT | viS | imm;
        case 6: return 0x10u << 25 | pick(1 << 24);
        case 7: return 0x11u << 25 | pick(1 << 24);
        case 8: return 0x12u << 25 | pick(1 << 24);
        case 9: return 0x13u << 25 | pick(1 << 24);
        case 10: return 0x1Cu << 25 | viT;
        case 11: return special(0x30) | dest | vfT | vfS;
        case 12: return special(0x31) | dest | vfT | vfS;
        case 13: return special(0x34) | dest | vfT | viS;
        case 14: return special(0x35) | dest | viT | vfS;
        case 15: return special(0x36) | dest | vfT | viS;
        case 16: return special(0x37) | dest | viT | vfS;
        case 17: return special(0x38) | dest | vfT | vfS;
        case 18: return special(0x39) | dest | vfT;
        case 19: return special(0x3A) | dest | vfT | vfS;
        case 20: return special(0x3B);
        case 21: return special(0x3C) | pick(4) << 21 | viT | vfS;
        case 22: return special(0x3D) | dest | vfT | viS;
        case 23: return special(0x3E) | 1u << (21 + pick(4)) | viT | viS;
        case 24: return special(0x3F) | dest | viT | viS;
        case 25: return special(pick(2) ? 0x68 : 0x69) | viT;
        default:
        {
            static const uint32_t integer[] = {0x30, 0x31, 0x32, 0x34, 0x35};
            return 0x80000000u | viT | viS | pick(32) << 6 | integer[pick(5)];
        }
        }
    }

    // Solo saltos hacia delante, para que todos los programas terminen.
    std::vector<uint32_t> program(uint32_t pairs)
    {
        std::vector<uint32_t> code(4096, 0u);
        bool slot = false;
        for (uint32_t i = 0; i < pairs; ++i)
        {
            uint32_t lo = lower(), up = upper();
            if (!slot && i + 14 < pairs && pick(8) == 0)
            {
                static const uint32_t branches[] = {0x20, 0x21, 0x28, 0x29, 0x2C, 0x2D, 0x2E, 0x2F};
                lo = branches[pick(8)] << 25 | pick(16) << 16 | pick(16) << 11 | (1 + pick(10));
                slot = true;
            }
            else
            {
                if (pick(20) == 0)
                {
                    up |= 0x80000000u;
                    const float immediate = static_cast<float>(static_cast<int>(pick(2000)) - 1000) / 7.0f;
                    std::memcpy(&lo, &immediate, 4);
                }
                slot = false;
            }
            code[i * 2] = lo;
            code[i * 2 + 1] = up;
        }
        // XGKICK de un paquete fijo y fin.
        code[pairs * 2] = 0x80000000u | (0x6Cu >> 2) << 6 | 0x3C;
        code[pairs * 2 + 1] = 0x000002FFu | 0x40000000u;
        code[pairs * 2 + 2] = 0u;
        code[pairs * 2 + 3] = 0x000002FFu;
        return code;
    }
};

int main(int argc, char **argv)
{
    const bool jit = std::atoi(argv[1]) != 0;
    const uint32_t count = argc > 2 ? static_cast<uint32_t>(std::atoi(argv[2])) : 3000u;
    selectJit(jit);
    _MM_SET_FLUSH_ZERO_MODE(_MM_FLUSH_ZERO_ON); // La VU no tiene denormales.
    static VU1Interpreter vu;
    void *gsStorage = std::calloc(1, 1 << 20);
    GS &gs = *reinterpret_cast<GS *>(gsStorage);
    for (uint32_t seed = 1; seed <= count; ++seed)
    {
        Generator generator{std::mt19937(seed)};
        std::vector<uint32_t> code = generator.program(20 + generator.pick(120));
        std::vector<uint32_t> data(4096);
        for (uint32_t &word : data)
        {
            const float value = static_cast<float>(static_cast<int>(generator.pick(200000)) - 100000) / 64.0f;
            std::memcpy(&word, &value, 4);
            if (generator.pick(12) == 0)
                word = generator.rng(); // Enteros, infinitos, NaN y denormales.
        }
        // Paquete que envia el XGKICK final: una etiqueta IMAGE con EOP y cuatro quadwords.
        data[0] = 0x8004u;
        data[1] = 0x08000000u;
        vu.reset();
        VU1State &state = vu.state();
        for (uint32_t reg = 1; reg < 32; ++reg)
            std::memcpy(state.vf[reg], &data[reg * 4], 16);
        for (uint32_t reg = 1; reg < 16; ++reg)
            state.vi[reg] = static_cast<int16_t>(generator.pick(1024));
        std::vector<uint8_t> packets;
        g_packets = &packets;
        uint8_t *memory = reinterpret_cast<uint8_t *>(data.data());
        vu.execute(reinterpret_cast<uint8_t *>(code.data()), 0x4000, memory, 0x4000, gs, nullptr, 0, generator.pick(1024), generator.pick(1024));

        // El programa ha pisado la etiqueta del paquete: el interprete aborta y no hay nada que comparar.
        if (data[0] != 0x8004u || data[1] != 0x08000000u)
        {
            std::printf("%u omitido\n", seed);
            continue;
        }

        // MAX y MINI con ceros de distinto signo pueden devolver cualquiera de los dos.
        auto dropNegativeZero = [](void *from, size_t words)
        {
            uint32_t *word = static_cast<uint32_t *>(from);
            std::replace(word, word + words, 0x80000000u, 0u);
        };
        dropNegativeZero(state.vf, 128);
        dropNegativeZero(state.acc, 4);
        dropNegativeZero(data.data(), data.size());

        // MAC, status y ciclos no se comparan: el traductor no los calcula.
        uint64_t hash[4] = {};
        auto mix = [&](int part, const void *from, size_t size)
        {
            uint64_t &h = hash[part];
            for (size_t i = 0; i < size; ++i)
                h = (h ^ static_cast<const uint8_t *>(from)[i]) * 1099511628211ull + 17;
        };
        mix(0, state.vf, sizeof(state.vf));
        mix(0, state.acc, sizeof(state.acc));
        mix(1, state.vi, sizeof(state.vi));
        mix(1, &state.q, 4);
        mix(1, &state.i, 4);
        mix(1, &state.clip, 4);
        mix(1, &state.pc, 4);
        mix(2, memory, 0x4000);
        mix(3, packets.data(), packets.size());
        std::printf("%u %016llx %016llx %016llx %016llx\n", seed, (unsigned long long)hash[0], (unsigned long long)hash[1],
                    (unsigned long long)hash[2], (unsigned long long)hash[3]);
    }
    return 0;
}
