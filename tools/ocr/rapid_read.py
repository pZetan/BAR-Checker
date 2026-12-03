# tools/ocr/rapid_read.py - the checker's OCR (chk3-run.ps1 Ocr-Region; the operator, 6 Oct 2026: RapidOCR for both reads, the
# player-list names and gui3's grid-menu cell, in place of Windows.Media.Ocr). One process per wrapper run, started by the
# wrapper's first OCR call and ended when the wrapper closes its input (or exits). Each request is one line on stdin,
# '<png path>\t<x>,<y>,<w>,<h>'; the answer is one 'ocr <text>' line per text box RapidOCR finds in that rectangle, 'ocr
# (no text)' when it finds none, or 'ocr-UNAVAILABLE <reason>', then the line 'END'.
# The rectangle is scaled x2 by nearest neighbour and read as it is - no inversion, no cleaning. MEASURED 6 Oct 2026 over every
# kept sweep capture (2696 player lists, 1065 menu cells): at x1, x2 and x3 every player list reads its roster (the only misses
# are the 18 Sep 2026 pregame captures, which show 'NullAI', and pl4-text-render-clipped-at-eight-glyphs, whose fault clips
# BamBamRVW); the menu cell reads nothing at x1 and the same text for every capture of one scene at x2 and x3. Windows OCR read
# the same images with a result the panel's background noise decided (the red BamBamRVW line skipped on some held frames).
# One inference thread: the sweep runs twelve wrappers at once, and one thread keeps the arithmetic order fixed.
import os, sys

def main():
    out = sys.stdout
    err = None
    try:
        sys.stderr = open(os.devnull, 'w')   # RapidOCR's own log goes to stderr; the answers are stdout only
        import numpy as np
        from PIL import Image
        from rapidocr import RapidOCR
        eng = RapidOCR(params={'Global.log_level': 'critical',
                               'EngineConfig.onnxruntime.intra_op_num_threads': 1,
                               'EngineConfig.onnxruntime.inter_op_num_threads': 1})
    except Exception as e:
        err = '%s: %s' % (type(e).__name__, e)
    for line in sys.stdin:
        line = line.rstrip('\r\n')
        if not line: continue
        if err is not None:
            out.write('ocr-UNAVAILABLE %s\nEND\n' % err); out.flush(); continue
        try:
            png, rect = line.split('\t')
            x, y, w, h = (int(v) for v in rect.split(','))
            im = Image.open(png).convert('RGB').crop((x, y, x + w, y + h)).resize((w * 2, h * 2), Image.NEAREST)
            r = eng(np.asarray(im)[:, :, ::-1].copy())   # BGR, the layout RapidOCR takes
            txts = [t for t in (list(r.txts) if r is not None and r.txts else []) if t.strip()]
            for t in txts: out.write('ocr %s\n' % t.replace('\n', ' '))
            if not txts: out.write('ocr (no text)\n')
        except Exception as e:
            out.write('ocr-UNAVAILABLE %s: %s\n' % (type(e).__name__, e))
        out.write('END\n'); out.flush()

if __name__ == '__main__':
    main()
