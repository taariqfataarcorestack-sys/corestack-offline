part of 'engine.dart';

/// One element of a row ready for line breaking.
final class _Chunk {
  _Chunk(this.box, {this.atom, this.discardable = false});

  final Box box;

  /// The atom class, for content chunks; null for spacing and glue.
  final AtomType? atom;

  /// Spacing that disappears at a line break.
  final bool discardable;

  /// Penalty for breaking after this chunk; null when no break is allowed.
  int? breakAfter;

  /// Extra cost of any break inside this chunk's context (nesting).
  int cost = 0;

  /// An explicit `\nobreak` follows.
  bool noBreak = false;

  /// A space between words, which a justified line stretches.
  bool stretchable = false;

  /// What ends the line when it breaks after this chunk (the hyphen of
  /// a hyphenated word).
  Box? preBreak;

  /// Re-lays the chunk to fit a width (a long fraction), as a last resort
  /// when it alone overflows a line.
  Box Function(double width)? fit;

  /// Right-to-left text run this chunk belongs to (words and their
  /// spaces), reordered right to left on each line.
  int? rtlRun;

  /// The character of a one-symbol atom.
  String? symbol;

  /// +1 opening bracket, -1 closing bracket.
  int bracket = 0;

  /// Ends an item of a list (`a = 0, \qquad b = 0`): a line breaking here
  /// starts the next item at the margin, not indented as a continuation.
  bool listGap = false;

  bool get isRel => atom == AtomType.rel;
}

/// How much a break costs, by where it is. Lower is better. A break inside
/// brackets costs more than an extra line, so it happens only when nothing
/// else fits.
abstract final class _Cost {
  /// Before (display) or after (inline) a relation: `=`, `<`, `\to`.
  static const relation = 0;

  /// At `+`, `−`, `±`, `∓`.
  static const additive = 300;

  /// At another binary operator (`\cup`, `\oplus`, …).
  static const binary = 400;

  /// At `×`, `·`, `∗`, `÷` and the like.
  static const multiplicative = 600;

  /// After a comma or semicolon (`x_1, x_2, …`).
  static const comma = 500;

  /// After a comma or semicolon followed by a wide space (`\quad`,
  /// `\qquad`): a list of separate equations, best split between them.
  static const listGap = -200;

  /// The width of space that marks such a list (em): after a comma, or on
  /// its own between two equations (`x = 1 \qquad y = 2`).
  static const listGapWidth = 0.9;

  /// Any other break in such a list: more than a line, so the equations
  /// stay whole when there is room for each.
  static const insideListItem = 3000;

  /// Restacking a fraction narrower (its numerator over several lines),
  /// times the square of how much narrower it has to get. It reads much
  /// worse than a break at a relation or operator, so it is a last resort,
  /// still better than an overfull line; and squeezing harder costs more,
  /// so a narrower width never switches to squeezing what a wider one
  /// left whole.
  static const refit = 20000;

  /// A continuation line that takes back its indent to fit: better than
  /// leaving a scrap of the formula on a line of its own.
  static const indentLoss = 600;

  /// A line other than the last filled less than [scrapFill] of its width
  /// (a lone `y`, `= 1`, `+ 1`): times the square of how much less. On top
  /// of [slack], so that such a scrap comes only when nothing else fits.
  static const scrap = 4000;

  /// See [scrap].
  static const scrapFill = 0.25;

  /// Between two bracketed groups, `(a+b)(c+d)`: worse than an extra
  /// line elsewhere, better than breaking inside brackets.
  static const juxtaposition = 1500;

  /// Breaking inside a formula that sits in text, where the text could
  /// break between words instead.
  static const insideFormula = 400;

  /// Per level of brackets around the break.
  static const depth = 5000;

  /// Each line.
  static const line = 1000;

  /// A line other than the last left short: times the square of the
  /// fraction of its width left empty.
  static const slack = 1000;

  /// The last line of several, when shorter than [shortLast] of the
  /// width: times the square of how much shorter (so one term does not
  /// hang alone on a line).
  static const shortLastLine = 1000;

  /// See [shortLastLine].
  static const shortLast = 0.4;

  static const _additive = {'+', '-', '−', '±', '∓', '∔'};
  static const _multiplicative = {
    '×',
    '·',
    '⋅',
    '∗',
    '*',
    '∘',
    '÷',
    '⊗',
    '⊙',
    '⊘',
    '⋆',
    '∙',
    '⨯',
    '/',
  };

  static int operator(_Chunk c) {
    if (c.isRel) return relation;
    final s = c.symbol;
    if (s != null && _additive.contains(s)) return additive;
    if (s != null && _multiplicative.contains(s)) return multiplicative;
    return binary;
  }
}

extension on _Engine {
  LineBreaking get _policy {
    final p = options.lineBreaking;
    if (p != LineBreaking.auto) return p;
    return options.displayMode ? LineBreaking.display : LineBreaking.tex;
  }

  /// Turns pieces into chunks with TeX spacing and break opportunities.
  List<_Chunk> _chunks(
    List<_Piece> pieces,
    LayoutContext ctx,
    LineBreaking policy,
  ) {
    final atoms = pieces.whereType<_Atom>().toList();
    _Engine._binToOrd(atoms);
    final chunks = <_Chunk>[];
    _Atom? previous;
    for (final p in pieces) {
      switch (p) {
        case _Break(:final penalty, :final preBreak):
          if (chunks.isEmpty) break;
          if (preBreak != null) chunks.last.preBreak = preBreak;
          if (penalty >= 10000) {
            chunks.last.noBreak = true;
          } else {
            final old = chunks.last.breakAfter;
            chunks.last.breakAfter = old == null
                ? penalty
                : math.min(old, penalty);
          }
        case _Glue(:final breakPenalty, :final rtlRun):
          chunks.add(
            _Chunk(p.box, discardable: breakPenalty != null || p.discardable)
              ..breakAfter = breakPenalty
              ..rtlRun = rtlRun
              ..stretchable = breakPenalty != null,
          );
        case _Atom():
          if (previous != null) {
            final code = _spacing[previous.type.index][p.type.index];
            if (code > 0 || (code < 0 && !p.ctx.isScript)) {
              final mu = switch (code.abs()) {
                1 => 3.0,
                2 => 4.0,
                _ => 5.0,
              };
              chunks.add(
                _Chunk(Box.kern(mu / 18 * p.ctx.scale), discardable: true),
              );
            }
          }
          final box = p.isChar && p.box.italic > 0
              ? Box.hbox([p.box, Box.kern(p.box.italic)])
              : p.box;
          chunks.add(
            _Chunk(box, atom: p.type)
              ..cost = p.breakCost
              ..rtlRun = p.rtlRun
              ..fit = p.fit
              ..symbol = p.symbol
              ..bracket = p.bracket,
          );
          previous = p;
      }
    }
    if (policy == LineBreaking.none) return chunks;

    final content = [
      for (var i = 0; i < chunks.length; i++)
        if (chunks[i].atom != null) i,
    ];
    // Text with math in it (`\text{… while } x = y \text{ holds …}`) breaks
    // between words first, keeping short formulas whole.
    final prose = pieces.any((p) => p is _Glue && p.breakPenalty != null);
    final inMath = prose ? _Cost.insideFormula : 0;
    // Bracket depth of each content chunk (an opening bracket is outside
    // its own pair, a closing one too).
    final depth = <int, int>{};
    var level = 0;
    for (final i in content) {
      final c = chunks[i];
      if (c.bracket < 0) level = math.max(0, level - 1);
      depth[i] = level;
      if (c.bracket > 0) level++;
    }

    // A list of equations (`a = 0, \qquad b = 0`, `x = 1, y = 2`,
    // `x + y = 3 \quad\text{and}\quad x - y = 1`): its items are split
    // at the top level by commas and wide spaces. Each such separator ends
    // a list item when
    // - it is a comma followed by a wide space (a list of anything);
    // - it is a comma between two items that each have a relation;
    // - it is a wide space with a relation on each side (words like
    //   "and" in between are items of their own).
    double spaceAfter(int k) {
      var gap = 0.0;
      for (var g = content[k] + 1; g < content[k + 1]; g++) {
        gap += chunks[g].box.width;
      }
      return gap;
    }

    final separators = <int, ({bool comma, bool wide})>{};
    // Inside brackets, only a comma and a wide space (a set's conditions,
    // `\{x : x > 0, \quad x \ne 1\}`): a list break there still pays for
    // the brackets, but less than breaking inside one of its items.
    final nestedLists = <int>{};
    for (var k = 0; k + 1 < content.length; k++) {
      final c = chunks[content[k]];
      final next = chunks[content[k + 1]];
      if (c.bracket > 0 || next.bracket < 0) continue;
      final comma =
          c.atom == AtomType.punct &&
          next.atom != AtomType.close &&
          next.atom != AtomType.punct;
      final wide = spaceAfter(k) >= _Cost.listGapWidth;
      if (depth[content[k]] != 0) {
        if (comma && wide) nestedLists.add(k);
        continue;
      }
      if (comma || wide) separators[k] = (comma: comma, wide: wide);
    }
    final listSeparators = <int>{};
    if (separators.isNotEmpty) {
      // Whether each item (between separators) has a top-level relation.
      final ends = separators.keys.toList()..sort();
      final itemHasRel = <bool>[];
      var from = 0;
      for (final end in [...ends, content.length - 1]) {
        var rel = false;
        for (var k = from; k <= end; k++) {
          if (depth[content[k]] == 0 && chunks[content[k]].isRel) rel = true;
        }
        itemHasRel.add(rel);
        from = end + 1;
      }
      for (final (t, k) in ends.indexed) {
        final (:comma, :wide) = separators[k]!;
        final list = comma
            ? wide || (itemHasRel[t] && itemHasRel[t + 1])
            : itemHasRel.take(t + 1).any((r) => r) &&
                  itemHasRel.skip(t + 1).any((r) => r);
        if (list) listSeparators.add(k);
      }
    }

    final listGaps = <_Chunk>{};
    // A wide space between equations: a list break where no comma is.
    for (final k in listSeparators) {
      if (separators[k]!.comma) continue;
      final c = chunks[content[k]];
      listGaps.add(c..listGap = true);
      _offer(c, _Cost.listGap);
    }
    for (var k = 0; k < content.length; k++) {
      final i = content[k];
      final c = chunks[i];
      final prev = k > 0 ? chunks[content[k - 1]] : null;
      final next = k + 1 < content.length ? chunks[content[k + 1]] : null;
      final nesting = depth[i]! * _Cost.depth + c.cost + inMath;
      final isOp = c.atom == AtomType.bin || c.atom == AtomType.rel;
      if (isOp) {
        final penalty = _Cost.operator(c) + nesting;
        if (policy == LineBreaking.tex) {
          // After the operator, unless another relation or a closing
          // symbol follows.
          if (next == null) continue;
          final nt = next.atom;
          if (nt == AtomType.rel ||
              nt == AtomType.close ||
              nt == AtomType.punct) {
            continue;
          }
          _offer(c, penalty);
        } else {
          // Before the operator: break after the previous content chunk.
          if (prev == null) continue;
          final pt = prev.atom;
          if (pt == AtomType.bin ||
              pt == AtomType.rel ||
              pt == AtomType.open ||
              pt == AtomType.punct) {
            continue;
          }
          _offer(prev, penalty);
        }
        continue;
      }
      if (next == null) continue;
      // After a comma or semicolon, before what follows.
      if (c.atom == AtomType.punct &&
          next.atom != AtomType.close &&
          next.atom != AtomType.punct) {
        if (listSeparators.contains(k)) {
          listGaps.add(c..listGap = true);
          _offer(c, _Cost.listGap + nesting);
        } else if (nestedLists.contains(k)) {
          _offer(c, _Cost.listGap + nesting - _Cost.depth ~/ 2);
        } else {
          _offer(c, _Cost.comma + nesting);
        }
        continue;
      }
      // Between two bracketed groups, `(a+b)(c+d)`.
      if (c.bracket < 0 && next.bracket > 0) {
        _offer(c, _Cost.juxtaposition + nesting);
      }
    }
    // In a list of equations, a break inside one of them costs more than
    // the extra line that splitting between them takes.
    if (listGaps.isNotEmpty) {
      for (final c in chunks) {
        final p = c.breakAfter;
        if (p != null && p > -10000 && !listGaps.contains(c)) {
          c.breakAfter = p + _Cost.insideListItem;
        }
      }
    }
    for (final c in chunks) {
      if (c.noBreak) c.breakAfter = null;
    }
    return chunks;
  }

  static void _offer(_Chunk c, int penalty) {
    final old = c.breakAfter;
    c.breakAfter = old == null ? penalty : math.min(old, penalty);
  }

  /// Chooses the breaks that minimise the total cost: the break penalties
  /// (relations before operators, nothing inside brackets unless it has
  /// to), a cost per line, squared slack on every line but the last, and a
  /// last line left very short. Returns the lines as boxes.
  List<Box> _breakLines(
    List<_Chunk> chunks,
    double maxWidth,
    LayoutContext ctx, {
    bool indentContinuation = true,
    bool justify = false,
  }) {
    if (chunks.isEmpty) return [const Box.empty()];
    final n = chunks.length;
    // Candidate breaks: after chunk i. -1 is the start, n-1 the end.
    final cand = <int>[-1];
    for (var i = 0; i < n - 1; i++) {
      final p = chunks[i].breakAfter;
      if (p != null && p < 10000) cand.add(i);
    }
    cand.add(n - 1);

    final prefix = List<double>.filled(n + 1, 0);
    for (var i = 0; i < n; i++) {
      prefix[i + 1] = prefix[i] + chunks[i].box.width;
    }
    int first(int a, int b) {
      while (a <= b && chunks[a].discardable) {
        a++;
      }
      return a;
    }

    int last(int a, int b) {
      while (b >= a && chunks[b].discardable) {
        b--;
      }
      return b;
    }

    // Width of chunks [a, b] without discardable chunks at either end.
    double width(int a, int b) {
      a = first(a, b);
      b = last(a, b);
      return a > b ? 0 : prefix[b + 1] - prefix[a];
    }

    // Where a line starting at chunk [a] begins: continuation lines are
    // indented, those starting with a relation aligned at the first one.
    double indentAt(
      (double, double) indent,
      int a, {
      required bool firstLine,
      bool newItem = false,
    }) {
      // The first line, and a line starting a list's next item, start at
      // the margin.
      if (firstLine || newItem) return 0;
      final s = first(a, n - 1);
      return s < n && chunks[s].isRel ? indent.$1 : indent.$2;
    }

    // With repeatOperator, a line ending before an operator also shows it.
    final gap = 0.2 * ctx.scale;
    _Chunk? operatorAfter(int end) {
      if (!options.repeatOperator) return null;
      var i = end + 1;
      while (i < n && chunks[i].discardable) {
        i++;
      }
      if (i >= n) return null;
      final a = chunks[i].atom;
      return a == AtomType.bin || a == AtomType.rel ? chunks[i] : null;
    }

    // Text with words (breaks between them): its lines keep their indent
    // and break between words instead.
    final prose = chunks.any((c) => c.stretchable);

    // Widths chunks re-lay to (by chunk and target width): the breaker
    // tries the same line many times.
    final fitted = <(int, double), double>{};
    double fittedWidth(int c, double target) =>
        fitted[(c, target)] ??= chunks[c].fit!(target).width;

    // The cheapest breaks with [indent]: (total cost, breaks as indexes
    // into cand).
    (double, List<int>) solve((double, double) indent) {
      final best = List<double>.filled(cand.length, double.infinity);
      final from = List<int>.filled(cand.length, -1);
      best[0] = 0;
      for (var k = 1; k < cand.length; k++) {
        final end = cand[k];
        final isLast = k == cand.length - 1;
        final penalty = isLast ? 0 : chunks[end].breakAfter!;
        for (var j = k - 1; j >= 0; j--) {
          // A forced break (\linebreak) cannot fall inside a line.
          if (j < k - 1 && chunks[cand[j + 1]].breakAfter! <= -10000) break;
          if (best[j] == double.infinity) continue;
          final start = cand[j] + 1;
          final indented = indentAt(
            indent,
            start,
            firstLine: j == 0,
            newItem: j > 0 && chunks[cand[j]].listGap,
          );
          final repeated = isLast ? null : operatorAfter(end);
          final hyphen = isLast ? null : chunks[end].preBreak;
          final w =
              width(start, end) +
              (repeated == null ? 0 : gap + repeated.box.width) +
              (hyphen?.width ?? 0);
          // A line too wide for its indent that starts with a relation or
          // an operator takes back as much of it as it needs (as the lines
          // are built below), rather than leave a scrap of the formula on a
          // line of its own; other lines break instead.
          final s0 = first(start, end);
          final opening =
              !prose &&
              s0 <= end &&
              (chunks[s0].isRel || chunks[s0].atom == AtomType.bin);
          final x = opening || w > maxWidth
              ? math.max(0.0, math.min(indented, maxWidth - w))
              : indented;
          final avail = maxWidth - x;
          double cost;
          if (w > avail) {
            // A chunk that can re-lay itself narrower (a long fraction) fits
            // when the rest of the line leaves it room, at a cost growing
            // with how much narrower it gets.
            double? refit;
            for (var c = start; c <= end; c++) {
              if (chunks[c].fit == null) continue;
              final target = avail - (w - chunks[c].box.width);
              if (target < avail * 0.2) continue;
              if (fittedWidth(c, target) > target + 1e-6) continue;
              refit = _Cost.refit.toDouble();
              break;
            }
            if (refit != null) {
              cost = refit;
            } else if (k - j > 1) {
              // Overfull: only a line that cannot be shorter may be. Longer
              // lines (earlier starts) only get wider.
              if (w > maxWidth * 1.5) break;
              continue;
            } else {
              cost = 1e6 + (w - avail) * 1e4;
            }
          } else {
            if (!isLast) {
              final slack = (avail - w) / avail;
              cost = _Cost.slack * slack * slack;
              final short = (_Cost.scrapFill - w / avail) / _Cost.scrapFill;
              if (short > 0) cost += _Cost.scrap * short * short;
            } else if (j > 0) {
              final short = (_Cost.shortLast - w / avail) / _Cost.shortLast;
              cost = short > 0 ? _Cost.shortLastLine * short * short : 0;
            } else {
              cost = 0;
            }
            if (x < indented - 1e-9) cost += _Cost.indentLoss;
          }
          final total = best[j] + cost + penalty + _Cost.line;
          if (total < best[k]) {
            best[k] = total;
            from[k] = j;
          }
        }
      }
      final breaks = <int>[];
      for (var k = cand.length - 1; k > 0; k = from[k]) {
        breaks.add(k);
      }
      return (best.last, breaks.reversed.toList());
    }

    // Continuation lines line up under the first relation while that
    // indent is a modest part of the width, else take the fixed indent: a
    // rule of width alone, so dragging the width switches it once.
    final aligned = indentContinuation
        ? _alignedIndent(chunks, maxWidth)
        : null;
    final indent =
        aligned ??
        (indentContinuation
            ? (_fixedIndent(maxWidth), _fixedIndent(maxWidth))
            : (0.0, 0.0));
    final (_, breaks) = solve(indent);

    final lines = <Box>[];
    var j = 0;
    for (final k in breaks) {
      final a = first(cand[j] + 1, cand[k]);
      final b = last(a, cand[k]);
      final repeated = k == cand.length - 1 ? null : operatorAfter(cand[k]);
      final hyphen = k == cand.length - 1 ? null : chunks[cand[k]].preBreak;
      final w =
          width(a, b) +
          (repeated == null ? 0 : gap + repeated.box.width) +
          (hyphen?.width ?? 0);
      // A line that cannot be made narrower gives up its indent first.
      final x = math.max(
        0.0,
        math.min(
          indentAt(
            indent,
            a,
            firstLine: j == 0,
            newItem: j > 0 && chunks[cand[j]].listGap,
          ),
          maxWidth - w,
        ),
      );
      final avail = maxWidth - x;
      final boxes = _visualOrder(chunks, a, b);
      // A line of one chunk that does not fit: re-lay it to fit.
      for (var k2 = a; k2 <= b; k2++) {
        final fit = chunks[k2].fit;
        if (fit == null) continue;
        final others = w - chunks[k2].box.width;
        if (w > avail && avail - others > 0) {
          final fitted = fit(avail - others);
          if (fitted.width < chunks[k2].box.width) {
            boxes[boxes.indexOf(chunks[k2].box)] = fitted;
          }
        }
      }
      if (repeated != null) {
        boxes
          ..add(Box.kern(gap))
          ..add(repeated.box);
      }
      if (hyphen != null) boxes.add(hyphen);
      // Justified: every line but the last (and those a \\ ends) has its
      // word spaces stretched to the full width, as TeX sets paragraphs.
      final forced = cand[k] < n - 1 && chunks[cand[k]].breakAfter! <= -10000;
      if (justify && k != cand.length - 1 && !forced) {
        final spaces = [
          for (var c = a + 1; c < b; c++)
            if (chunks[c].stretchable) chunks[c].box,
        ];
        final extra = avail - width(a, b) - (hyphen?.width ?? 0);
        if (spaces.isNotEmpty && extra > 0) {
          for (final s in spaces) {
            boxes[boxes.indexOf(s)] = Box.kern(s.width + extra / spaces.length);
          }
        }
      }
      if (x > 0) boxes.insert(0, Box.kern(x));
      lines.add(boxes.isEmpty ? const Box.empty() : Box.hbox(boxes));
      j = k;
    }
    return lines;
  }

  /// Boxes of chunks [a, b] in visual order: words of a right-to-left
  /// text run are reversed within the line (UAX #9 rule L2 for the run).
  static List<Box> _visualOrder(List<_Chunk> chunks, int a, int b) {
    final out = <Box>[];
    var i = a;
    while (i <= b) {
      final run = chunks[i].rtlRun;
      if (run == null) {
        out.add(chunks[i].box);
        i++;
        continue;
      }
      var j = i;
      while (j + 1 <= b && chunks[j + 1].rtlRun == run) {
        j++;
      }
      for (var k = j; k >= i; k--) {
        out.add(chunks[k].box);
      }
      i = j + 1;
    }
    return out;
  }

  /// The fixed indent of continuation lines (display breaking only): at
  /// most a fifth of the width.
  double _fixedIndent(double maxWidth) => _policy == LineBreaking.display
      ? math.min(options.continuationIndent, maxWidth * 0.2)
      : 0;

  /// Indents that line continuation lines up under the first relation:
  /// (lines starting with a relation, other lines), or null when there is
  /// no relation, alignment is off, or the indent would take more than
  /// 30% of the width.
  (double, double)? _alignedIndent(List<_Chunk> chunks, double maxWidth) {
    if (_policy != LineBreaking.display || !options.alignContinuation) {
      return null;
    }
    var x = 0.0;
    for (var i = 0; i < chunks.length; i++) {
      final c = chunks[i];
      if (c.isRel) {
        // Operators on later lines line up after the relation.
        var after = x + c.box.width;
        if (i + 1 < chunks.length && chunks[i + 1].discardable) {
          after += chunks[i + 1].box.width;
        }
        return after > maxWidth * 0.3 ? null : (x, after);
      }
      x += c.box.width;
    }
    return null;
  }

  /// Stacks lines of one formula; returns the box and the baseline of the
  /// last line.
  (Box, double) _stackBroken(List<Box> lines, LayoutContext ctx) {
    final gap = (options.displayMode ? 0.3 : 0.2) * ctx.scale;
    final children = <(Box, double, double)>[];
    var y = 0.0;
    for (var i = 0; i < lines.length; i++) {
      if (i > 0) {
        final skip = math.max(
          1.2 * ctx.scale,
          lines[i - 1].depth + lines[i].height + gap,
        );
        y += skip;
      }
      children.add((lines[i], y, 0));
    }
    return (Box.vbox(children), y);
  }

  /// Splits a top-level `\text{…}` into words so it can wrap.
  void _textWords(TextGroupNode n, LayoutContext ctx, List<_Piece> out) {
    final textCtx = ctx.textModeHere;
    final space = shaper.shape(' ', textCtx.textFont).width * textCtx.scale;
    for (final child in n.body.nodes) {
      if (child is! TextNode) {
        out.add(_Atom(_textNode(child, textCtx), AtomType.ord, ctx));
        continue;
      }
      final rtl = isRtlText(child.text);
      if (rtl && _segmentsMode) {
        // Paragraph pieces cannot reorder; keep the run whole.
        out.add(_Atom(_textNode(child, textCtx), AtomType.ord, ctx));
        continue;
      }
      final run = rtl ? ++_rtlRuns : null;
      // Line break opportunities (UAX #14): each segment is a word with
      // its trailing spaces, which become glue that vanishes at a break.
      final text = child.text;
      final cuts = [0, for (final b in lineBreaks(text)) b.offset, text.length];
      // Where each character of the text starts in the source (escapes,
      // ligatures and accents make the two differ), or null when they
      // cannot be lined up.
      final span = child.span;
      final source = span.end <= result.source.text.length
          ? result.source.text.substring(span.start, span.end)
          : '';
      final starts = _alignText(text, source);
      for (var k = 0; k + 1 < cuts.length; k++) {
        final segment = text.substring(cuts[k], cuts[k + 1]);
        final word = segment.trimRight();
        final spaces = segment.length - word.length;
        if (word.isNotEmpty) {
          // Each word points at its own source, so a line or a tap maps
          // to words.
          final whole = info(child);
          ItemInfo partInfo(int from, int to) => starts == null
              ? whole
              : whole.withSpan(
                  SourceSpan(
                    span.start + starts[from],
                    span.start + starts[to],
                  ),
                );
          // In a justified paragraph, English words may break where TeX's
          // patterns allow, a hyphen ending the line (\hyphenpenalty).
          final letters = RegExp(r'[A-Za-z]+').firstMatch(word);
          final points = _hyphenating && letters != null && run == null
              ? [
                  for (final p in hyphenationPoints(letters[0]!))
                    letters.start + p,
                ]
              : const <int>[];
          final cutsInWord = [0, ...points, word.length];
          for (var c = 0; c + 1 < cutsInWord.length; c++) {
            final piece = word.substring(cutsInWord[c], cutsInWord[c + 1]);
            final pieceInfo = partInfo(
              cuts[k] + cutsInWord[c],
              cuts[k] + cutsInWord[c + 1],
            );
            if (c > 0) {
              out.add(
                _Break(
                  _Engine._hyphenPenalty,
                  preBreak: _shapeText(
                    '-',
                    textCtx.textFont,
                    textCtx,
                    pieceInfo,
                  ).decorate(color: ctx.color),
                ),
              );
            }
            out.add(
              _Atom(
                _shapeText(
                  piece,
                  textCtx.textFont,
                  textCtx,
                  pieceInfo,
                ).decorate(color: ctx.color),
                AtomType.ord,
                ctx,
              )..rtlRun = run,
            );
          }
        }
        final last = k + 2 == cuts.length;
        if (spaces > 0) {
          out.add(
            _Glue(Box.kern(space * spaces), breakPenalty: 100, rtlRun: run),
          );
        } else if (!last) {
          // A break without a space (CJK, after a hyphen).
          out.add(_Glue(const Box.empty(), breakPenalty: 50, rtlRun: run));
        }
      }
    }
  }

  /// The source offset where each character of [text] starts, and its
  /// end ([text].length + 1 entries), lining it up with the [source] it
  /// was read from: equal characters match one to one; a control
  /// sequence (with a following group or character for an accent), a
  /// TeX ligature (`--`, `---`, quotes) or a run of spaces gives the
  /// characters it made. Null when they cannot be lined up.
  static List<int>? _alignText(String text, String source) {
    if (source.length == text.length && source == text) {
      return [for (var i = 0; i <= text.length; i++) i];
    }
    final starts = List<int>.filled(text.length + 1, 0);
    var t = 0, s = 0;
    while (t < text.length) {
      if (s >= source.length) return null;
      final sc = source[s];
      if (sc == text[t]) {
        // A ligature of hyphens or quotes reads as one character.
        starts[t++] = s++;
        continue;
      }
      final from = s;
      if (sc == r'\') {
        s++;
        if (s < source.length && RegExp('[A-Za-z]').hasMatch(source[s])) {
          while (s < source.length && RegExp('[A-Za-z]').hasMatch(source[s])) {
            s++;
          }
          while (s < source.length && source[s] == ' ') {
            s++;
          }
        } else if (s < source.length) {
          s++;
        }
        // An accent's argument belongs to the accented character.
        if (s < source.length && source[s] == '{') {
          final close = source.indexOf('}', s);
          if (close > s && close - s <= 4) s = close + 1;
        } else if (s < source.length &&
            source[s] != text[t] &&
            RegExp('[A-Za-z]').hasMatch(source[s])) {
          s++;
        }
      } else if (sc == '-' || sc == '`' || sc == "'") {
        while (s < source.length && source[s] == sc) {
          s++;
        }
      } else if (sc == '~') {
        s++;
      } else if (sc == '{' || sc == '}' || sc == ' ') {
        s++;
        continue;
      } else {
        return null;
      }
      // The characters this source unit made: up to the next character
      // the source shows plainly.
      starts[t++] = from;
      while (t < text.length &&
          (s >= source.length || text[t] != source[s]) &&
          !RegExp(r'[\s\w]').hasMatch(text[t])) {
        starts[t++] = from;
      }
    }
    starts[text.length] = source.length;
    return starts;
  }
}
