import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/features/groups/groups_provider.dart';
import 'package:helper/features/groups/groups_screen.dart';
import 'package:helper/features/students/students_provider.dart';
import 'package:helper/features/students/students_screen.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('GroupsScreen header shows both groups and students count badges and no mini stats bar', (tester) async {
    final groups = <GroupModel>[
      GroupModel(
        id: 'g1',
        name: 'مجموعة 1',
        type: GroupType.center,
        subject: 'رياضيات',
        days: const [],
        createdAt: DateTime.now(),
      ),
      GroupModel(
        id: 'g2',
        name: 'مجموعة 2',
        type: GroupType.online,
        subject: 'فيزياء',
        days: const [],
        createdAt: DateTime.now(),
      ),
    ];

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GroupsProvider>.value(
            value: _FakeGroupsProvider(groups: groups, totalStudents: 35),
          ),
        ],
        child: const MaterialApp(
          home: GroupsScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify title
    expect(find.text('إدارة المجموعات'), findsOneWidget);

    // Verify header subtitle exists with proper Arabic pluralization
    expect(find.text('مجموعتان · ٣٥ طالب'), findsOneWidget);

    // Verify mini stats bar items are gone
    expect(find.text('حصص اليوم'), findsNothing);
  });

  testWidgets('GroupsScreen header subtitle formats 3 groups and 1 student properly', (tester) async {
    final groups = <GroupModel>[
      GroupModel(id: 'g1', name: 'مجموعة 1', type: GroupType.center, days: const [], createdAt: DateTime.now()),
      GroupModel(id: 'g2', name: 'مجموعة 2', type: GroupType.online, days: const [], createdAt: DateTime.now()),
      GroupModel(id: 'g3', name: 'مجموعة 3', type: GroupType.center, days: const [], createdAt: DateTime.now()),
    ];

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GroupsProvider>.value(
            value: _FakeGroupsProvider(groups: groups, totalStudents: 1),
          ),
        ],
        child: const MaterialApp(
          home: GroupsScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // 3 groups and 1 student -> "٣ مجموعات · طالب واحد"
    expect(find.text('٣ مجموعات · طالب واحد'), findsOneWidget);
  });

  testWidgets('StudentsScreen header shows both groups and students count badges and no mini stats bar', (tester) async {
    final students = <StudentModel>[
      StudentModel(
        id: 's1',
        name: 'أحمد محمود',
        phone: '01000000001',
        parentPhone: '01000000002',
        level: 1,
        groupId: 'g1',
        createdAt: DateTime.now(),
      ),
    ];

    final groups = <GroupModel>[
      GroupModel(
        id: 'g1',
        name: 'مجموعة 1',
        type: GroupType.center,
        subject: 'رياضيات',
        days: const [],
        createdAt: DateTime.now(),
      ),
      GroupModel(
        id: 'g2',
        name: 'مجموعة 2',
        type: GroupType.online,
        subject: 'فيزياء',
        days: const [],
        createdAt: DateTime.now(),
      ),
      GroupModel(
        id: 'g3',
        name: 'مجموعة 3',
        type: GroupType.other,
        subject: 'كيمياء',
        days: const [],
        createdAt: DateTime.now(),
      ),
    ];

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<StudentsProvider>.value(
            value: _FakeStudentsProvider(students: students),
          ),
          ChangeNotifierProvider<GroupsProvider>.value(
            value: _FakeGroupsProvider(groups: groups, totalStudents: 1),
          ),
        ],
        child: const MaterialApp(
          home: StudentsScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify title
    expect(find.text('سجل الطلاب'), findsOneWidget);

    // Verify header subtitle exists with students and groups count
    expect(find.text('١ طالب · ٣ مجموعة'), findsOneWidget);

    // Verify old mini stats bar items are gone
    expect(find.text('الطلاب النشطون'), findsNothing);
    expect(find.text('المتميزون'), findsNothing);
  });

  testWidgets('StudentsScreen renders grouped student items with avatar and quick actions', (tester) async {
    final students = <StudentModel>[
      StudentModel(
        id: 's1',
        name: 'أحمد محمود',
        phone: '01000000001',
        parentPhone: '01000000002',
        level: 1,
        groupId: 'g1',
        createdAt: DateTime.now(),
      ),
      StudentModel(
        id: 's2',
        name: 'سارة علي',
        phone: '01000000003',
        parentPhone: '01000000004',
        level: 1,
        groupId: 'g2',
        createdAt: DateTime.now(),
      ),
    ];

    final groups = <GroupModel>[
      GroupModel(
        id: 'g1',
        name: 'مجموعة النخبة',
        type: GroupType.center,
        subject: 'رياضيات',
        days: const [],
        createdAt: DateTime.now(),
      ),
      GroupModel(
        id: 'g2',
        name: 'مجموعة الأوائل',
        type: GroupType.online,
        subject: 'فيزياء',
        days: const [],
        createdAt: DateTime.now(),
      ),
    ];

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<StudentsProvider>.value(
            value: _FakeStudentsProvider(students: students),
          ),
          ChangeNotifierProvider<GroupsProvider>.value(
            value: _FakeGroupsProvider(groups: groups, totalStudents: 2),
          ),
        ],
        child: const MaterialApp(
          home: StudentsScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify student names and group names (strictly 2 clean lines)
    expect(find.text('أحمد محمود'), findsOneWidget);
    expect(find.text('مجموعة النخبة'), findsOneWidget);
    expect(find.text('سارة علي'), findsOneWidget);
    expect(find.text('مجموعة الأوائل'), findsOneWidget);

    // Verify initial letter avatars
    expect(find.text('أ'), findsOneWidget);
    expect(find.text('س'), findsOneWidget);

    // Verify quick action buttons (WhatsApp and Finance)
    expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsNWidgets(2));
    expect(find.byIcon(Icons.payments_outlined), findsNWidgets(2));

    // Verify wide "الملف الشخصي" button is completely gone
    expect(find.text('الملف الشخصي'), findsNothing);
  });
}

class _FakeGroupsProvider extends ChangeNotifier implements GroupsProvider {
  final List<GroupModel> _groups;
  final int _totalStudents;

  _FakeGroupsProvider({
    required List<GroupModel> groups,
    required int totalStudents,
  })  : _groups = groups,
        _totalStudents = totalStudents;

  @override
  List<GroupModel> get groups => _groups;

  @override
  List<GroupModel> get pausedGroups => [];

  @override
  int get totalStudentsCount => _totalStudents;

  @override
  bool get loading => false;

  @override
  String? get error => null;

  @override
  GroupSortType get sortType => GroupSortType.byDate;

  @override
  List<GroupModel> getByType(String? type) => _groups;

  @override
  List<GroupModel> getPausedByType(String? type) => [];

  @override
  int getStudentCount(String groupId) => 0;

  @override
  GroupModel? getGroup(String id) =>
      _groups.where((g) => g.id == id).firstOrNull ?? _groups.firstOrNull;

  @override
  GroupModel? getGroupById(String id) =>
      _groups.where((g) => g.id == id).firstOrNull ?? _groups.firstOrNull;

  @override
  Future<void> loadGroups({bool silent = false}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeStudentsProvider extends ChangeNotifier implements StudentsProvider {
  final List<StudentModel> _students;

  _FakeStudentsProvider({required List<StudentModel> students}) : _students = students;

  @override
  List<StudentModel> get students => _students;

  @override
  List<StudentModel> get allStudents => _students;

  @override
  int get archivedCount => 0;

  @override
  bool get loading => false;

  @override
  String? get errorMessage => null;

  @override
  String get searchQuery => '';

  @override
  String? get selectedGroupId => null;

  @override
  String? get groupFilter => null;

  @override
  StudentSortType get sortType => StudentSortType.alphabetical;

  @override
  Future<void> loadStudents({bool silent = false}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
