/*
 * ============================================================================
 *  Title:    MAIN
 *  Author:   J. Zbiciak
 * ============================================================================
 *  Main Simulator Driver File for Emscripten -- web page variant
 * ============================================================================
 *  Derived from jzintv_em.c (jzIntv's own Emscripten driver) for the
 *  1001 Nights level editor's in-page player.  Changes from jzintv_em.c:
 *   - command line comes from the page (Module.arguments) instead of a
 *     fixed argv, so the page chooses ROM, EXEC/GROM and key map files;
 *   - emulation is paced by wall-clock time instead of one frame per
 *     requestAnimationFrame (correct speed on 120/144 Hz screens);
 *   - no click-to-start: the page resumes the audio context itself;
 *   - small exported hooks (reset, pause) for the page's buttons.
 *  The embedded files (mini EXEC / GROM, fake ECS) still come from
 *  emscripten/web_files.c, so a ROM can run without Mattel's files.
 * ============================================================================
 */

#include "config.h"

#include <signal.h>
#include "plat/plat.h"
#include "lzoe/lzoe.h"
#include "file/file.h"
#include "periph/periph.h"
#include "cp1600/cp1600.h"
#include "mem/mem.h"
#include "ecs/ecs.h"
#include "icart/icart.h"
#include "bincfg/bincfg.h"
#include "bincfg/legacy.h"
#include "pads/pads.h"
#include "pads/pads_cgc.h"
#include "pads/pads_intv2pc.h"
#include "avi/avi.h"
#include "gfx/gfx.h"
#include "gfx/palette.h"
#include "snd/snd.h"
#include "ay8910/ay8910.h"
#include "demo/demo.h"
#include "stic/stic.h"
#include "speed/speed.h"
#include "debug/debug_.h"
#include "event/event.h"
#include "ivoice/ivoice.h"
#include "jlp/jlp.h"
#include "locutus/locutus_adapt.h"
#include "cheat/cheat.h"
#include "cfg/mapping.h"
#include "sdl_jzintv.h"
#include "cfg/cfg.h"

#include "emscripten/web_files.h"
#include <emscripten/html5.h>
#include <emscripten/emscripten.h>

cfg_t intv;

double elapsed(int);

/*
 * ============================================================================
 *  RELEASE      -- Program name / release
 * ============================================================================
 */
static char * release(void)
{
    static char buf[16];

    snprintf(buf, 16, "%d.%d", JZINTV_VERSION_MAJOR, JZINTV_VERSION_MINOR);

    return buf;
}

#if 1
/*
 * ============================================================================
 *  CART_NAME    -- Look for a game name in a cartridge image.
 * ============================================================================
 */
static const char * cart_name(void)
{
    static char *name_buf = NULL;
    static size_t name_buf_alloc = 0;
    const size_t max_header_name_len = 64;
    uint16_t title_addr, lo, hi, ch;
    int year = 0;
    int ps;
    size_t i = 0;
    const char *base_name;
    char *s1, *s2;

    if (name_buf)
        name_buf[0] = 0;

    if ((base_name = intv.cart_name) != NULL)
    {
        i = 0;
        year = intv.cart_year;
        goto got_name;
    }

    if ((base_name = strrchr(intv.fn_game, '/')) == NULL &&
        (base_name = strrchr(intv.fn_game, '\\')) == NULL)
        base_name = intv.fn_game;
    else
        base_name++;

    periph_t *const intv_periph = AS_PERIPH(intv.intv);

    lo = periph_peek(intv_periph, intv_periph, 0x500A, ~0U);
    hi = periph_peek(intv_periph, intv_periph, 0x500B, ~0U);

    if ((lo | hi) & 0xFF00)
        goto got_name;

    title_addr = ((hi << 8) | lo);

    year = 1900 + (int)periph_peek(intv_periph, intv_periph, title_addr, ~0U);

    if (year < 1977 || year > 2050)
        goto got_name;

    for (i = 0; i != max_header_name_len; i++)
    {
        ch = periph_peek(intv_periph, intv_periph,
                         title_addr + (uint32_t)i + 1, ~0U);


        /* Add 9 for room for date and NUL terminator */
        if (i + 9 >= name_buf_alloc)
        {
            name_buf_alloc = 2*name_buf_alloc > 256 ? 2*name_buf_alloc : 256;
            name_buf = REALLOC(name_buf, char, name_buf_alloc);
            if (!name_buf)
                return NULL;
        }

        name_buf[i] = ch;

        if (ch == 0)
            break;

        if (ch < 32 || ch > 126)
        {
            name_buf[i] = 0;
            goto got_name;
        }
    }
    name_buf[i] = 0;

    ps = 1;
    i  = 0;
    for (s1 = s2 = name_buf; *s1; s1++)
        if (!isspace(*s1) || !ps)
        {
            *s2++ = *s1;
            ps = isspace(*s1);
            if (!ps)
                i = s2 - name_buf;
        }
    name_buf[i] = 0;

got_name:
    if (i == 0)
    {
        const size_t base_len = strlen(base_name);

        if (base_len + 9 >= name_buf_alloc)
        {
            name_buf_alloc =
                2*name_buf_alloc > base_len + 9u ? 2*name_buf_alloc 
                                                 : base_len + 9u;

            name_buf = REALLOC(name_buf, char, name_buf_alloc);
            if (!name_buf)
                return NULL;
        }

        strcpy(name_buf, base_name);
    }

    strip_bad_utf8(name_buf, name_buf);
    i = strlen(name_buf);

    if (year >= 1977 && year <= 2050)
        snprintf(name_buf + i, 8, " (%4d)", year);

    return name_buf;
}
#endif

/*
 * ============================================================================
 *  ELAPSED      -- Returns amount of time that's elapsed since the program
 *                  started, in CP1610 clock cycles (895kHz)
 * ============================================================================
 */
double elapsed(int restart)
{
    static double start;
    static int init = 0;
    double now;

    if (!init || restart)
    {
        start = get_time();
        init = 1;
    }

    now = get_time();

    return (now - start) * (intv.pal_mode ? 1000000. : 894886.25);
}


/* ------------------------------------------------------------------------ */
/*  Command line handed over by the page.  Deep-copied: getopt permutes    */
/*  argv, and Emscripten's argv lives on the stack of callMain().          */
/* ------------------------------------------------------------------------ */
LOCAL int    web_argc = 0;
LOCAL char **web_argv = NULL;

enum jzintv_state
{
    JZINTV_RELOAD,
    JZINTV_RESTART,
    JZINTV_RUNNING
};

LOCAL enum jzintv_state jzintv_state = JZINTV_RELOAD;
LOCAL void jzintv_state_machine(void);

/*
 * ============================================================================
 *  In the beginning, there was a main....
 * ============================================================================
 */
int jzintv_entry_point(int argc, char *argv[])
{
    int i;

    lzoe_register("$LZOE$/", lzoe_web_files);

    web_argc = argc;
    web_argv = CALLOC(char *, argc + 1);
    for (i = 0; i < argc; i++)
        web_argv[i] = strdup(argv[i]);
    web_argv[argc] = NULL;

    /* -------------------------------------------------------------------- */
    /*  Platform-specific initialization.                                   */
    /* -------------------------------------------------------------------- */
    if (plat_init())
    {
        fprintf(stderr, "Error initializing.\n");
        exit(1);
    }

    jzintv_state = JZINTV_RELOAD;
    emscripten_set_main_loop(jzintv_state_machine, 0, 0);

    return 0;
}

/* ------------------------------------------------------------------------ */
/*  Sound.  Makefile.web builds snd/snd_sdl.c with SDL_OpenAudio renamed to  */
/*  this.  jzIntv asks for 16-bit mono and lets SDL change the format, then */
/*  converts itself with SDL_AudioCVT, which its Emscripten build leaves    */
/*  out -- and Web Audio always gives float, so snd_init() failed and the   */
/*  game was silent.  Passing NULL makes SDL take exactly 'wanted' and do   */
/*  the conversion internally.                                              */
/* ------------------------------------------------------------------------ */
int web_SDL_OpenAudio(SDL_AudioSpec *wanted, SDL_AudioSpec *actual)
{
    if (SDL_OpenAudio(wanted, NULL) < 0)
        return -1;
    if (actual)
        *actual = *wanted;
    return 0;
}

/* ------------------------------------------------------------------------ */
/*  Hooks for the page.                                                     */
/* ------------------------------------------------------------------------ */
EMSCRIPTEN_KEEPALIVE void web_reset(void)
{
    intv.do_reset = 2;          /* one-shot reset (see RUNNING below)       */
}

EMSCRIPTEN_KEEPALIVE void web_pause(int on)
{
    intv.do_pause = on ? PAUSE_ON : PAUSE_OFF;
}

EMSCRIPTEN_KEEPALIVE int web_running(void)
{
    return jzintv_state == JZINTV_RUNNING;
}

/* Emulated CPU cycles so far (the page can check the speed with it).      */
EMSCRIPTEN_KEEPALIVE double web_cycles(void)
{
    return (double)intv.cp1600.periph.now;
}

/* Benchmark: run 'cycles' CPU cycles flat out (video and sound included); */
/* returns the seconds it took.  The game advances, so only for testing.   */
EMSCRIPTEN_KEEPALIVE double web_bench(double cycles)
{
    double t0 = get_time(), done = 0;
    if (jzintv_state != JZINTV_RUNNING)
        return -1;
    while (done < cycles)
        done += periph_tick(AS_PERIPH(intv.intv), 14934);
    return get_time() - t0;
}

void jzintv_state_machine(void)
{
    static double cycles = 0, icyc;
    static double next_cycles = 0;
    static double disp_time, reset_time, curr_time, last_frame;
    static uint32_t s_cnt = 0;
    static bool paused = 0;
    static char title[128];

    switch (jzintv_state)
    {
      case JZINTV_RELOAD:
      {
        disp_time = get_time();
        reset_time = disp_time;

        memset(&intv, 0, sizeof(intv));

        cfg_init(&intv, web_argc, web_argv);
        init_disp_width(0);
        jzp_flush();

        snprintf(title, 128, "jzintv %.32s : %.64s", release(), cart_name());
        title[127] = 0;
        gfx_set_title(&intv.gfx,title);

        jzp_printf("Starting jzIntv...\n");
        jzp_flush();

        jzintv_state = JZINTV_RESTART;
        return;
      }

      case JZINTV_RESTART:
      {
        elapsed(1);

        icyc   = 0;
        s_cnt  = 0;
        cycles = 0;
        next_cycles = 0;
        last_frame = get_time();
        speed_resync(&(intv.speed));

        if (!intv.debugging)
            intv.debug.step_count = ~0U;

        paused = false;
        jzintv_state = JZINTV_RUNNING;
        return;
      }

      case JZINTV_RUNNING:
      {
        /* ---------------------------------------------------------------- */
        /*  Run as many CPU cycles as wall-clock time says, at most a few   */
        /*  frames' worth (after a hidden tab or a stall, don't race).      */
        /* ---------------------------------------------------------------- */
        const double hz = intv.pal_mode ? 1000000. : 894886.25;
        double t = get_time(), dt = t - last_frame;
        last_frame = t;
        if (dt < 0. || dt > 0.25)
            dt = 1. / 60.;
        next_cycles += dt * hz;
        if (next_cycles > cycles + 3 * 14934)
            next_cycles = cycles + 3 * 14934;

        while (cycles < next_cycles) {
            uint64_t max_step = 5;
            int do_reset = intv.do_reset;

            if (intv.do_reload)
            {
                jzintv_state = JZINTV_RELOAD;
                return;
            }

            if (do_reset)
            {
                if (intv.do_reset == 2)
                    intv.do_reset = 0;
                max_step = 1000; /* arbitrary */
                intv.gfx.scrshot |= GFX_RESET;
                gfx_vid_enable(&(intv.gfx), 0);
                snd_play_silence(&(intv.snd));
                if (s_cnt == 40)
                    gfx_set_bord(&(intv.gfx), 0);
            } else
            {
                if (s_cnt > 140)
                {
                    break;
                } else if (s_cnt)
                {
                    s_cnt = 0;
                    periph_reset(intv.intv);
                }
                /* This is incredibly hackish, and is an outgrowth of my
                 * decoupled tick architecture.  */
                if (intv.cp1600.req_q.horizon > intv.cp1600.periph.now)
                    max_step =
                        (uint32_t)
                        (intv.cp1600.req_q.horizon - intv.cp1600.periph.now);
                else
                    max_step = 5;
                if (max_step > 20000) max_step = 20000;
                if (max_step < 5) max_step = 5;
            }

            if (intv.do_pause != PAUSE_NOP)
            {
                const bool was_paused = paused;

                paused = intv.do_pause == PAUSE_TOG ? !paused
                       : intv.do_pause == PAUSE_OFF ? false : true;

                intv.do_pause = PAUSE_NOP;

                if (was_paused && !paused)
                    speed_resync(&(intv.speed));
                return;
            }

            if (intv.chg_evt_map)
            {
                event_change_active_map(&intv.event,
                                        (ev_map_change_req)intv.chg_evt_map);
                pad_reset_inputs(&intv.pad0);
                pad_reset_inputs(&intv.pad1);
                intv.chg_evt_map = 0;
            }

            if (paused)
            {
                intv.gfx.dirty = 1;
                gfx_stic_tick(&intv.gfx);
                intv.event.periph.tick(AS_PERIPH(&intv.event), 0);
                next_cycles = cycles;
                return;
            } else if (do_reset)
            {
                intv.gfx.dirty = 1;
                gfx_stic_tick(&intv.gfx);
                intv.event.periph.tick(AS_PERIPH(&intv.event), 10000);
                cycles += 10000;
                next_cycles = cycles;
                return;
            } else
            {
                intv.gfx.scrshot &= ~GFX_RESET;
                cycles += periph_tick(AS_PERIPH(intv.intv), max_step);
            }

            if (!intv.debugging && intv.debug.step_count == 0)
                intv.debug.step_count = ~0U;

            curr_time = get_time();

            if (!intv.debugging && !do_reset && (curr_time > disp_time + 1.0))
            {
                disp_time = curr_time;
                icyc = cycles;

                /* keep the counters small (doubles lose precision) */
                if (curr_time > (reset_time + 60.0))
                {
                    reset_time = curr_time;
                    elapsed(1);
                    cycles -= icyc;
                    next_cycles -= icyc;
                    icyc = 0;
                }
            }

            if (do_reset)
            {
                intv.cp1600.r[7] = 0x1000;
                gfx_vid_enable(&(intv.gfx), 0);
                s_cnt++;
            }
        }
        return;
      }
    }
}


/* "Needed" elsewhere... */
void dump_state(void)
{
    return;
}

/* ======================================================================== */
/*  This program is free software; you can redistribute it and/or modify    */
/*  it under the terms of the GNU General Public License as published by    */
/*  the Free Software Foundation; either version 2 of the License, or       */
/*  (at your option) any later version.                                     */
/*                                                                          */
/*  This program is distributed in the hope that it will be useful,         */
/*  but WITHOUT ANY WARRANTY; without even the implied warranty of          */
/*  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU       */
/*  General Public License for more details.                                */
/*                                                                          */
/*  You should have received a copy of the GNU General Public License along */
/*  with this program; if not, write to the Free Software Foundation, Inc., */
/*  51 Franklin Street, Fifth Floor, Boston, MA 02110-1301 USA.             */
/* ======================================================================== */
/*                 Copyright (c) 2018-+Inf, Joseph Zbiciak                  */
/* ======================================================================== */
