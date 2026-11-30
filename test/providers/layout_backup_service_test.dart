import 'package:flauncher/database.dart';
import 'package:flauncher/providers/layout_backup_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FLauncherDatabase source;
  late FLauncherDatabase target;

  setUp(() {
    source = FLauncherDatabase.inMemory();
    target = FLauncherDatabase.inMemory();
  });

  tearDown(() async {
    await source.close();
    await target.close();
  });

  test('restores the layout and skips apps that are absent on the target', () async {
    final installed = AppsCompanion.insert(packageName: 'example.present', name: 'Present', version: '1');
    final absent = AppsCompanion.insert(packageName: 'example.absent', name: 'Absent', version: '1');
    await source.persistApps([installed, absent]);
    await target.persistApps([installed]);
    final category = await source.insertCategory(
      CategoriesCompanion.insert(name: 'Favorites', order: 1),
    );
    await source.insertSpacer(LauncherSpacersCompanion.insert(height: 24, order: 0));
    await source.insertAppsCategories([
      AppsCategoriesCompanion.insert(categoryId: category, appPackageName: 'example.present', order: 0),
      AppsCategoriesCompanion.insert(categoryId: category, appPackageName: 'example.absent', order: 1),
    ]);
    await target.insertCategory(CategoriesCompanion.insert(name: 'Old row', order: 0));

    final backup = await LayoutBackupService(source).exportLayout();
    expect(await LayoutBackupService(target).restoreLayout(backup), 1);
    expect((await target.getCategories()).single.name, 'Favorites');
    expect((await target.getLauncherSpacers()).single.height, 24);
    expect((await target.getAppsCategories()).single.appPackageName, 'example.present');
    expect((await target.getApplications()).single.packageName, 'example.present');
  });

  test('rejects an invalid layout before replacing existing rows', () async {
    await target.insertCategory(CategoriesCompanion.insert(name: 'Keep', order: 0));
    await expectLater(
      LayoutBackupService(target).restoreLayout(
        '{"version":1,"categories":[],"spacers":[{"height":0,"order":0}]}',
      ),
      throwsFormatException,
    );
    expect((await target.getCategories()).single.name, 'Keep');
  });
}
