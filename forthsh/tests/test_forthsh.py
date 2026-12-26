# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)
"""Drive forthsh in the CamelForth model and check the 26-character
display. Run from the repository root: python -m unittest discover tests"""

import queue
import sys
import threading
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
from camelsim import Abort, Stop, load_forthsh  # noqa: E402

KEYS = {"UP": 128, "DOWN": 129, "LEFT": 130, "RIGHT": 131, "HOME": 132,
        "END": 133, "PGUP": 134, "PGDN": 135, "DEL": 136, "INS": 137,
        "ENTER": 13, "ESC": 27, "CLEAR": 27, "BS": 8, "ON": 14, "TAB": 9, "^E": 5, "^S": 19}


def keys(*parts):
    """Each part is a key name from KEYS, or text typed key by key."""
    out = []
    for p in parts:
        out.extend([KEYS[p]] if p in KEYS else [ord(c) for c in p])
    return out


class Session:
    """forthsh loaded fresh; FORTH-SHELL runs on a thread and blocks in KEY."""

    def __init__(self):
        self.f = load_forthsh()
        self.f.evaluate_text("0 BLINK-RATE !")
        self.q = queue.Queue()
        self.idle = threading.Event()
        self.thread = None
        self.error = None
        self.pending = None
        self.shown = ""

    def _wait_key(self):
        if self.q.empty():
            self.shown = self.f.display
            self.idle.set()
        return self.q.get()

    def _feed(self, peek=False):
        """KEY? blocks like KEY while no key is queued: the user is idle."""
        if self.pending is None:
            self.pending = self._wait_key()
        if self.pending is None:
            raise Stop
        if peek:
            return True
        k, self.pending = self.pending, None
        return k

    def _run_shell(self):
        try:
            self.f.evaluate_text("FORTH-SHELL")
        except Stop:
            pass
        except Exception as e:  # surfaced by shell()
            self.error = e
        self.idle.set()

    def shell(self, *parts):
        """Type keys into the running shell; return the display it waits on."""
        if self.thread is None:
            self.f.feeder = self._feed
            self.thread = threading.Thread(target=self._run_shell, daemon=True)
            self.idle.clear()
            self.thread.start()
            self.idle.wait(5)
        self.idle.clear()
        for k in keys(*parts):
            self.q.put(k)
        if not self.idle.wait(5):
            raise AssertionError("shell did not come back to KEY")
        if self.error:
            raise self.error
        return self.shown

    def close(self):
        if self.thread:
            self.q.put(None)
            self.thread.join(5)

    def forth(self, text):
        self.f.evaluate_text(text)
        return self

    def addr(self, word):
        self.f.evaluate_text(word)
        return self.f.pop()

    def stack(self):
        f, out, a = self.f, [], self.f.sp
        while a < 0xEF00:
            x = f.get(a)
            out.insert(0, x - 0x10000 if x & 0x8000 else x)
            a += 2
        return out

    def line(self, blk, lin):
        """Source line as stored, without disturbing the block buffer."""
        f = self.f
        if f.get(self.addr("BLK-CUR")) == blk:
            base = self.addr("BLK-BUF")
        else:
            base = self.addr("RAMDISK") + (blk - 1) * 1024
        return f.string(base + lin * 64, 64).rstrip()


class ShellTest(unittest.TestCase):
    def setUp(self):
        self.s = Session()

    def tearDown(self):
        self.s.close()


class TestLoad(ShellTest):
    def test_sources_load_with_clean_stack(self):
        self.assertEqual(self.s.stack(), [])

    def test_line26_pads_to_width(self):
        self.s.forth(': T S" hello" LINE26 ; T')
        self.assertEqual(self.s.f.display, "hello".ljust(26))


class TestOutsideShell(ShellTest):
    def test_abort_quote_prints_then_aborts(self):
        self.s.forth(': CHK ABORT" too big" ;')
        with self.assertRaises(Abort):
            self.s.forth("1 CHK")
        self.assertTrue(self.s.f.display.startswith("too big"))

    def test_output_words_reach_kernel(self):
        self.s.forth("13 EMIT 42 . -7 .")
        self.assertTrue(self.s.f.display.startswith("42 -7 "))


class TestBlocks(ShellTest):
    def test_block_update_save(self):
        self.s.forth(": T 2 BLOCK 5 88 FILL UPDATE SAVE-BUFFERS ; T")
        self.s.forth("EMPTY-BUFFERS")
        self.assertEqual(self.s.line(2, 0), "XXXXX")

    def test_switching_blocks_writes_back(self):
        self.s.forth(": T 1 BLOCK 3 65 FILL UPDATE 2 BLOCK DROP ; T")
        self.s.forth("EMPTY-BUFFERS")
        self.assertEqual(self.s.line(1, 0), "AAA")

    def test_block_range_aborts_outside_shell(self):
        with self.assertRaises(Abort):
            self.s.forth("9 BLOCK")


class TestRun(ShellTest):
    def test_define_and_run(self):
        self.s.shell(": SQUARE DUP * ;", "ENTER")
        d = self.s.shell("5 SQUARE .", "ENTER")
        self.assertEqual(d, "0       25".ljust(26))
        self.assertEqual(self.s.stack(), [])

    def test_stack_prefix_shows_depth_and_top(self):
        d = self.s.shell("1 2 -345", "ENTER")
        self.assertEqual(d[:7], "3  -345")
        self.assertEqual(self.s.stack(), [1, 2, -345])

    def test_tab_cycles_stack_items(self):
        d = self.s.shell("10 20 30", "ENTER", "TAB")
        self.assertEqual(d.rstrip(), "3    20 #1")

    def test_typing_shows_tail_and_cursor(self):
        d = self.s.shell("1 2 3 4 5 6 7 8 9 10 11")
        self.assertEqual(d, "1 2 3 4 5 6 7 8 9 10 11_  ")

    def test_long_line_scrolls_over_the_whole_display(self):
        text = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
        self.assertEqual(self.s.shell(text), text[-25:] + "_")
        d = self.s.shell(*["LEFT"] * 36)
        self.assertEqual(d, "\x7f" + text[1:26])

    def test_line_holds_80_characters(self):
        self.s.shell(r"\ " + "x" * 90, "ENTER")
        self.s.shell("LEFT")
        self.assertEqual(len(self.s.f.last_line), 80)

    def test_cursor_keys_edit_inside_the_line(self):
        d = self.s.shell("1 9 + .", "LEFT", "LEFT", "LEFT", "LEFT", "LEFT", "2")
        self.assertEqual(d.rstrip(), "1 2\x7f+ .")
        d = self.s.shell("INS", "RIGHT", "ENTER")
        self.assertEqual(d.rstrip(), "0       3")
        d = self.s.shell("12 .", "LEFT", "LEFT", "LEFT", "DEL", "ENTER")
        self.assertEqual(d.rstrip(), "0       1")

    def test_left_and_right_bring_back_the_last_line(self):
        d = self.s.shell("7 .", "ENTER")
        self.assertEqual(d.rstrip(), "0       7")
        d = self.s.shell("LEFT")
        self.assertEqual(d.rstrip(), "7 ._")
        d = self.s.shell("ENTER", "RIGHT")
        self.assertEqual(d.rstrip(), "\x7f .")
        d = self.s.shell("8", "ENTER")
        self.assertEqual(d.rstrip(), "0       8")

    def test_space_goes_on_with_the_output_only(self):
        d = self.s.shell("5 3 .", "ENTER", " ")
        self.assertEqual(d.rstrip(), "3 _")
        d = self.s.shell("+ .", "ENTER")
        self.assertEqual(d.rstrip(), "0       8")
        d = self.s.shell(": SQ DUP * ;", "ENTER", " ")
        self.assertEqual(d.rstrip(), " _")      # the > prompt is no result
        d = self.s.shell("NOPE", "ENTER", " ")
        self.assertEqual(d.rstrip(), " _")      # nor is an error

    def test_editor_and_tab_keep_the_typed_line(self):
        d = self.s.shell("10 20", "ENTER", "1 2 +", "TAB")
        self.assertEqual(d.rstrip(), "2    10 #1")
        d = self.s.shell("LEFT")
        self.assertEqual(d.rstrip(), "1 2 +_")
        d = self.s.shell("^E")
        self.assertEqual(d.rstrip(), "E 01:00 _")
        d = self.s.shell("Q", "LEFT")
        self.assertEqual(d.rstrip(), "1 2 +_")
        self.assertEqual(self.s.stack(), [10, 20])

    def test_h_is_text_except_as_first_key_after_an_error(self):
        d = self.s.shell("NOPE", "ENTER", "1 H")
        self.assertEqual(d.rstrip(), "1 H_")
        d = self.s.shell("CLEAR", "H")
        self.assertEqual(d.rstrip(), "H_")

    def test_program_can_use_accept(self):
        self.s.shell(": ASK PAD 80 ACCEPT PAD SWAP TYPE ;", "ENTER")
        d = self.s.shell("ASK", "ENTER", "HELLO", "ENTER")
        self.assertEqual(d.rstrip(), "0       HELLO")

    def test_undefined_word_then_help(self):
        self.s.shell(": SQUARE DUP * ;", "ENTER")
        d = self.s.shell("SQUAR", "ENTER")
        self.assertEqual(d.rstrip(), " -13 SQUAR ?")
        d = self.s.shell("H")
        self.assertEqual(d.rstrip(), "?SQUAR? near SQUARE")

    def test_underflow_is_reported_and_repaired(self):
        d = self.s.shell("DROP", "ENTER")
        self.assertEqual(d.rstrip(), "  -4 DROP stack?")
        self.assertEqual(self.s.stack(), [])

    def test_abort_quote_message(self):
        self.s.shell(': CHK ABORT" too big" ;', "ENTER")
        d = self.s.shell("1 CHK", "ENTER")
        self.assertEqual(d.rstrip(), "  -2 too big")

    def test_error_keeps_older_stack(self):
        self.s.shell("1 2", "ENTER", "3 NOPE", "ENTER")
        self.assertEqual(self.s.stack(), [1, 2])

    def test_typing_after_error_starts_new_line(self):
        self.s.shell("NOPE", "ENTER")
        d = self.s.shell("4")
        self.assertEqual(d.rstrip(), "4_")

    def test_multiline_definition(self):
        d = self.s.shell(": SUM3", "ENTER")
        self.assertEqual(d.rstrip(), "0       ]")
        d = self.s.shell("+ + ;", "ENTER", "1 2 3 SUM3 .", "ENTER")
        self.assertEqual(d.rstrip(), "0       6")

    def test_dot_s_is_captured(self):
        d = self.s.shell("1 2 3 .S", "ENTER")
        self.assertEqual(d.rstrip(), "3     3 1 2 3")

    def test_each_output_line_waits_for_enter(self):
        self.s.shell(': T ." FIRST" CR ." SECOND" CR ." THIRD" CR ;', "ENTER")
        d = self.s.shell("T", "ENTER")
        self.assertEqual(d.rstrip(), "FIRST")
        d = self.s.shell("X", "ESC")            # only ENTER goes on
        self.assertEqual(d.rstrip(), "FIRST")
        d = self.s.shell("ENTER")
        self.assertEqual(d.rstrip(), "SECOND")
        d = self.s.shell("ENTER")
        self.assertEqual(d.rstrip(), "0       THIRD")

    def test_on_stops_a_program_that_waits(self):
        self.s.shell(': T 5 ." ONE" CR ." TWO" CR 6 ;', "ENTER", "1 2", "ENTER")
        d = self.s.shell("T", "ENTER", "ON")
        self.assertEqual(d.rstrip(), " -28 T break")
        self.assertEqual(self.s.stack(), [1, 2])
        d = self.s.shell("+ .", "ENTER")
        self.assertEqual(d.rstrip(), "0       3")

    def test_on_does_not_hide_an_error(self):
        d = self.s.shell("7 . NOPE", "ENTER", "ON")
        self.assertEqual(d.rstrip(), " -13 NOPE ?")

    def test_exit_shell_gives_on_back_to_the_kernel(self):
        self.s.shell("EXIT-SHELL", "ENTER")
        self.s.thread.join(5)
        self.s.forth("ONBREAK @ ' BREAK =")
        self.assertEqual(self.s.stack(), [-1])

    def test_full_line_waits_for_enter(self):
        d = self.s.shell(": L 14 0 DO I . LOOP ; L", "ENTER")
        self.assertEqual(d, "0 1 2 3 4 5 6 7 8 9 10 11 ")
        d = self.s.shell("ENTER")
        self.assertEqual(d.rstrip(), "0       12 13")

    def test_more_off_does_not_wait(self):
        self.s.shell("0 MORE !", "ENTER")
        d = self.s.shell("1 . CR 2 .", "ENTER")
        self.assertEqual(d.rstrip(), "0       2")

    def test_output_too_wide_for_the_stack_has_the_whole_display(self):
        text = "ABCDEFGHIJKLMNOPQRSTUVWX"
        d = self.s.shell(': W ." ' + text + '" ; 5 W', "ENTER")
        self.assertEqual(d.rstrip(), text)
        d = self.s.shell("TAB")
        self.assertEqual(d.rstrip(), "1     5 >")
        d = self.s.shell("W", "ENTER", " ")
        self.assertEqual(d.rstrip(), text + " _")

    def test_output_before_an_error_waits_for_enter(self):
        d = self.s.shell("7 . NOPE", "ENTER")
        self.assertEqual(d.rstrip(), "7")
        d = self.s.shell("ENTER")
        self.assertEqual(d.rstrip(), " -13 NOPE ?")

    def test_output_before_the_editor_waits_for_enter(self):
        d = self.s.shell("7 . E", "ENTER")
        self.assertEqual(d.rstrip(), "7")
        d = self.s.shell("ENTER")
        self.assertEqual(d.rstrip(), "E 01:00 _")

    def test_bad_block_number_in_shell(self):
        d = self.s.shell("9 BLOCK", "ENTER")
        self.assertEqual(d.rstrip(), " -35 BLOCK block?")
        self.assertEqual(self.s.stack(), [])

    def test_tick_unknown_word(self):
        d = self.s.shell("' NOPE", "ENTER")
        self.assertEqual(d.rstrip(), " -13 NOPE ?")

    def test_dot_quote_output(self):
        d = self.s.shell(': HI ." hello" ;', "ENTER", "HI", "ENTER")
        self.assertEqual(d.rstrip(), "0       hello")

    def test_blinking_cursor_polls_key_q(self):
        self.s.forth("3 BLINK-RATE !")
        d = self.s.shell("^E", "I", "1")
        self.assertIn(d.rstrip(), ("I*01:00 1_", "I*01:00 1"))

    def test_nested_forth_shell_is_ignored(self):
        d = self.s.shell("FORTH-SHELL 1", "ENTER")
        self.assertEqual(d.rstrip(), "1     1 >")

    def test_restart_after_kernel_abort(self):
        with self.assertRaises(Abort):
            self.s.shell(": X POSTPONE NOPE ;", "ENTER")
        self.s.f.quit_reset()
        self.s.error, self.s.thread = None, None
        self.s.forth("SH-ACTIVE @")
        self.assertNotEqual(self.s.f.pop(), 0)
        d = self.s.shell("2 3 +", "ENTER")
        self.assertEqual(d.rstrip(), "1     5 >")

    def test_exit_shell(self):
        self.s.shell("EXIT-SHELL", "ENTER")
        self.s.thread.join(5)
        self.assertFalse(self.s.thread.is_alive())


class TestEditor(ShellTest):
    def test_edit_save_load_test_loop(self):
        d = self.s.shell("^E")
        self.assertEqual(d.rstrip(), "E 01:00 _")
        d = self.s.shell("I", ": SQUARE DUP * ;", "ESC")
        self.assertEqual(d[:8], "E*01:00 ")
        d = self.s.shell("S")
        self.assertEqual(d.rstrip(), "E 01:00 saved")
        d = self.s.shell("L")
        self.assertEqual(d.rstrip(), "0       >")
        d = self.s.shell("6 SQUARE .", "ENTER")
        self.assertEqual(d.rstrip(), "0       36")
        self.assertEqual(self.s.line(1, 0), ": SQUARE DUP * ;")

    def test_horizontal_scroll(self):
        d = self.s.shell("^E", "I", "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        self.assertEqual(d, "I*01:00 JKLMNOPQRSTUVWXYZ_")
        d = self.s.shell("HOME")
        self.assertEqual(d, "I*01:00 _123456789ABCDEFGH")

    def test_lines_blocks_and_navigation(self):
        self.s.shell("^E", "I", "one", "ENTER", "two", "ESC")
        d = self.s.shell("UP")
        self.assertEqual(d[2:8], "01:00 ")
        d = self.s.shell("+")
        self.assertEqual(d[2:8], "02:00 ")
        d = self.s.shell("UP")
        self.assertEqual(d[2:8], "01:15 ")
        d = self.s.shell("1G")
        self.assertEqual(d.rstrip(), "E 01:01 two_")
        self.assertEqual(self.s.line(1, 1), "two")

    def test_count_prefix_display(self):
        d = self.s.shell("^E", "12")
        self.assertEqual(d[:8], "E #  12 ")

    def test_insert_overwrite_delete(self):
        self.s.shell("^E", "I", ": SQUARE DUP * ;", "ESC", "0")
        self.s.shell(*(["RIGHT"] * 13), "I", "2 * ", "ESC")
        self.assertEqual(self.s.line(1, 0), ": SQUARE DUP 2 * * ;")
        self.s.shell("0", "R", "#", "ESC")
        self.assertEqual(self.s.line(1, 0), "# SQUARE DUP 2 * * ;")
        self.s.shell("0", "D")
        self.assertEqual(self.s.line(1, 0), " SQUARE DUP 2 * * ;")
        self.s.shell("X")
        self.assertEqual(self.s.line(1, 0), "")

    def test_insert_refuses_to_push_text_off_the_line(self):
        self.s.shell("^E", "R", "x" * 64, "ESC", "0", "I", "y")
        self.assertEqual(self.s.line(1, 0), "x" * 64)
        self.assertIn("line full", self.s.f.frames[-1])

    def test_undo_and_redo(self):
        self.s.shell("^E", "I", "keep", "ESC", "DOWN", "UP", "0", "X")
        self.assertEqual(self.s.line(1, 0), "")
        d = self.s.shell("U")
        self.assertEqual(self.s.line(1, 0), "keep")
        self.assertIn("undone", d)
        self.s.shell("U")
        self.assertEqual(self.s.line(1, 0), "")

    def test_open_kill_yank_put(self):
        self.s.shell("^E", "I", "a", "ENTER", "b", "ESC", "UP", "O", "x", "ESC")
        self.assertEqual([self.s.line(1, i) for i in range(3)], ["a", "x", "b"])
        self.s.shell("K")
        self.assertEqual([self.s.line(1, i) for i in range(3)], ["a", "b", ""])
        self.s.shell("P")
        self.assertEqual([self.s.line(1, i) for i in range(3)], ["a", "b", "x"])

    def test_search_and_find_definition(self):
        self.s.shell("^E", "I", ": AAA 1 ;", "ENTER", ": BBB 2 ;", "ESC")
        self.s.shell("+", "I", ": CCC AAA BBB ;", "ESC")
        d = self.s.shell("W", "BBB", "ENTER")
        self.assertEqual(d[2:8], "01:01 ")
        d = self.s.shell("/", "AAA", "ENTER")
        self.assertEqual(d[2:8], "02:00 ")
        d = self.s.shell("N")
        self.assertEqual(d[2:8], "01:00 ")

    def test_load_error_opens_editor_at_the_word(self):
        self.s.shell("^E", "I", ": OK1 1 ;", "ENTER", ": BAD NOPE ;", "ESC")
        d = self.s.shell("L")
        self.assertEqual(d.rstrip(), " -13 NOPE ?")
        d = self.s.shell("^E")
        self.assertEqual(d.rstrip(), "E 01:01 : BAD _OPE ;")

    def test_help_from_source_then_goto_definition(self):
        self.s.shell("^E", "DOWN", "DOWN", "I",
                     ": CUBE ( n -- n3 ) DUP DUP * * ;", "ESC", "L")
        d = self.s.shell("HELP CUBE", "ENTER")
        self.assertEqual(d, "?CUBE ( n -- n3 ) DUP DUP ")
        d = self.s.shell("^E")
        self.assertEqual(d[:8], "E 01:02 ")

    def test_editor_help_on_kernel_word(self):
        self.s.shell("^E", "I", "1 2 SWAP", "ESC")
        d = self.s.shell("LEFT", "H")
        self.assertEqual(d.rstrip(), "?SWAP word, no source")

    def test_vp_edit_word_opens_block(self):
        d = self.s.shell("2 VP-EDIT", "ENTER")
        self.assertEqual(d.rstrip(), "E 02:00 _")

    def test_thru_and_nested_load(self):
        self.s.shell("^E", "I", "1 CONSTANT ONE 3 LOAD", "ESC", "+")
        self.s.shell("I", ": TWO ONE ONE + ;", "ESC", "+")
        self.s.shell("I", "5 CONSTANT FIVE", "ESC", "S", "ESC")
        d = self.s.shell("1 2 THRU TWO FIVE + .", "ENTER")
        self.assertEqual(d.rstrip(), "0       7")

    def test_load_nesting_limit(self):
        self.s.shell("^E", "I", "1 LOAD", "ESC", "L")
        self.assertEqual(self.s.f.frames[-1].rstrip(), "-256 LOAD load nesting")
        self.assertEqual(self.s.stack(), [])

    def test_esc_returns_to_run(self):
        d = self.s.shell("^E", "ESC")
        self.assertEqual(d.rstrip(), "0       >")


if __name__ == "__main__":
    unittest.main()
