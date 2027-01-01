// Run flutter test tool/preview.dart to regenerate the fixture screenshots.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:nomi/ledger.dart';
import 'package:nomi/main.dart';

void main() {
  testWidgets('Nomi phone previews', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    await t.runAsync(() async {
      for (final name in ['Inter', 'Manrope', 'MaterialIcons']) {
        final font = FontLoader(name)
          ..addFont(
            rootBundle.load(
              name == 'MaterialIcons'
                  ? 'fonts/MaterialIcons-Regular.otf'
                  : 'fonts/$name.ttf',
            ),
          );
        await font.load();
      }
    });
    final l = Ledger(
      sqlite3.openInMemory(),
      File('schema.sql').readAsStringSync(),
    );
    final k = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(key: k, child: Nomi(l, {'INR': 'Indian rupee'})),
    );
    Future<void> save(String name) async {
      await t.pumpAndSettle();
      await t.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 450));
      });
      await t.pumpAndSettle();
      await t.runAsync(() async {
        final image =
            await (k.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 1.5);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('design/$name.png').writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
    }

    await save('intro');
    Future<void> tap(String label) async {
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }

    await tap('Skip introduction');
    await tap('INR');
    await tap('Lock INR & finish');
    l.run("insert into accounts values('bank','Bank','bank',0)");
    l.movement('opening', 4400000, 'bank', incoming: true);
    l.movement('income', 510000, 'cash', incoming: true, category: 'Freelance');
    l.movement('expense', 85000, 'cash', category: 'Groceries');
    for (int i = 1; i <= 124; i++) {
      l.run("insert into marks values('main',?,?,null)", [
        i == 1 ? 1 : i + 38,
        today,
      ]);
    }
    await tap('Continue to Nomi');
    await save('home');
    await t.tap(find.byIcon(Icons.grid_view_rounded));
    await save('savings');
    l.run(
      "insert into bills(id,name,basis,anchor,cadence,estimate,auto_log) values('electric','Electricity','variable',?,'Once',124000,1)",
      [today],
    );
    l.cycles();
    await t.tap(find.byIcon(Icons.menu_rounded));
    await t.pumpAndSettle();
    await tap('Bills');
    await tap('Electricity');
    await save('bill');
  });
}
