// SPDX-License-Identifier: Apache-2.0
//
// Long gameplay comparison. Usage: sim <frames> <seed> <mash%> [min_clears] [min_wipes]
//
//  1. GAME_FIX=0 against the original 1x2 design, every clock. The syncs must match
//     exactly; colour is one clock later because it is now registered.
//  2. GAME_FIX=1 (what gets taped out) against a C++ model of the rules, every frame.
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>

double sc_time_stamp() { return 0; }

int main(int argc, char **argv) {
    if (argc < 4) return 2;
    const long frames = atol(argv[1]);
    srand(atoi(argv[2]));
    const int mash = atoi(argv[3]);
    const long min_clears = argc > 4 ? atol(argv[4]) : 0;
    const long min_wipes = argc > 5 ? atol(argv[5]) : 0;

    Vtop *t = new Vtop;
    auto tick = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
    t->rst_n = 0;
    t->ui = 0;
    for (int i = 0; i < 10; i++) tick();
    t->rst_n = 1;

    long cyc = 0, pic_bad = 0, model_bad = 0, locks = 0, clears = 0, wipes = 0, blocked = 0;
    int prev = 0, ui = 0, target = 0;
    bool g[20][10] = {};
    int by = 40, fc = 5, lq = 0, rq = 0;

    for (long f = 0; f < frames; f++) {
        for (int c = 0; c < 420000; c++) {
            tick();
            cyc++;
            const int o = t->uo_o, a = t->uo_a;
            if (cyc > 3 && a != ((o & 0x88) | (prev & 0x77))) {
                if (pic_bad++ < 5) printf("picture mismatch: frame %ld clock %d\n", f, c);
            }
            prev = o;
            if (c == 200000) {  // change the buttons in the middle of a frame
                int l = 0, r = 0;
                if (rand() % 100 < mash) { l = rand() & 1; r = rand() & 1; }
                else if (f & 1) { l = t->fc_b > target; r = t->fc_b < target; }
                ui = l | (r << 1) | ((rand() % 100 < 92) << 2) | ((f % 97 == 0) << 7);
                t->ui = ui;
                t->eval();
                prev = t->uo_o;
            }
        }
        // the rules, one frame at a time
        const int L = ui & 1, R = (ui >> 1) & 1, D = (ui >> 2) & 1;
        const bool above = by < 240;
        const int fr = above ? 0 : (by - 240) / 10, nr = fr == 19 ? 19 : fr + 1;
        bool full = false;
        int cr = 0;
        for (int i = 0; i < 20; i++) {
            bool x = true;
            for (int k = 0; k < 10; k++) x &= g[i][k];
            if (x) { full = true; cr = i; }
        }
        const bool falls = by < 430 && (above ? (by < 235 || !g[0][fc]) : !g[nr][fc]);
        const bool landed = !falls, spawn = !g[0][5] && !above;
        const bool lo = !above && fc > 0 && g[fr][fc - 1], ro = !above && fc < 9 && g[fr][fc + 1];
        const bool lp = L && !lq, rp = R && !rq;
        int nfc = fc, nby = by;
        if (landed) nfc = 5;
        else if (lp && fc > 0 && !lo) nfc--;
        else if (rp && fc < 9 && !ro) nfc++;
        if ((lp && lo) || (rp && ro)) blocked++;
        if (full) {
            for (int i = cr; i > 0; i--)
                for (int k = 0; k < 10; k++) g[i][k] = g[i - 1][k];
            for (int k = 0; k < 10; k++) g[0][k] = false;
            clears++;
        } else if (falls) {
            if (nfc == fc) nby += D ? 5 : 2;  // a sideways step takes the whole frame
        } else {
            if (spawn) {
                if (g[fr][fc]) { printf("a block overlapped a settled cell, frame %ld\n", f); model_bad++; }
                g[fr][fc] = true;
                locks++;
            } else {
                for (auto &x : g) for (bool &y : x) y = false;
                wipes++;
            }
            nby = 40;
            const long n = locks + wipes;  // fill rows for a while, then stack column 5
            target = (n / 22) % 2 ? 5 : n % 10;
        }
        by = nby; fc = nfc; lq = L; rq = R;
        bool bad = t->by_b != by || t->fc_b != fc;
        for (int i = 0; i < 200; i++)
            bad |= ((t->rootp->top__DOT__chain_b[i / 32] >> (i % 32)) & 1) != (unsigned)g[i / 10][i % 10];
        if (bad && model_bad++ < 5) printf("model mismatch: frame %ld\n", f);
    }
    printf("%ld clocks: %ld picture mismatches, %ld model mismatches | %ld blocks, %ld clears, %ld game overs, "
           "%ld blocked side moves\n", cyc, pic_bad, model_bad, locks, clears, wipes, blocked);
    if (clears < min_clears || wipes < min_wipes) { printf("did not reach the required coverage\n"); return 1; }
    return (pic_bad || model_bad) ? 1 : 0;
}
