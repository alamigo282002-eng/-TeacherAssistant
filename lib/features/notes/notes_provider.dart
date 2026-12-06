import 'package:flutter/foundation.dart';
import '../../data/models/note_model.dart';
import '../../data/repositories/note_repository.dart';

class NotesProvider extends ChangeNotifier {
  final NoteRepository _noteRepo;

  NotesProvider({
    NoteRepository? noteRepo,
  })  : _noteRepo = noteRepo ?? NoteRepository();

  List<NoteModel> _notes = [];
  bool _loading = false;
  String _activeCategory = 'all'; // all, pinned, student, group, general, class
  String? _selectedStudentId;
  String? _selectedGroupId;
  String? _selectedTag;
  String _searchQuery = '';
  String? _error;

  List<NoteModel> get notes => _notes;
  bool get loading => _loading;
  String get activeCategory => _activeCategory;
  String? get selectedStudentId => _selectedStudentId;
  String? get selectedGroupId => _selectedGroupId;
  String? get selectedTag => _selectedTag;
  String get searchQuery => _searchQuery;
  String? get error => _error;

  bool get hasActiveFilters =>
      _activeCategory != 'all' ||
      _selectedStudentId != null ||
      _selectedGroupId != null ||
      (_selectedTag != null && _selectedTag != 'all') ||
      _searchQuery.isNotEmpty;

  List<NoteModel> get filteredNotes {
    return _notes.where((note) {
      // 1. Category / Type filter
      if (_activeCategory == 'pinned' && !note.isPinned) return false;
      if (_activeCategory == 'student' && note.type != 'student') return false;
      if (_activeCategory == 'group' && note.type != 'group') return false;
      if (_activeCategory == 'general' && note.type != 'general' && note.type == 'student') return false;
      if (_activeCategory == 'general' && note.type != 'general' && note.type == 'group') return false;
      if (_activeCategory == 'class' && note.type != 'group' && note.type != 'student') return false;

      // 2. Target specific filters
      if (_selectedStudentId != null && (note.type != 'student' || note.targetId != _selectedStudentId)) {
        return false;
      }
      if (_selectedGroupId != null && (note.type != 'group' || note.targetId != _selectedGroupId)) {
        return false;
      }

      // 3. Tag filter
      if (_selectedTag != null && _selectedTag != 'all' && note.category != _selectedTag) {
        return false;
      }

      // 4. Search query
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matches = note.content.toLowerCase().contains(q);
        if (!matches) return false;
      }

      return true;
    }).toList();
  }

  List<NoteModel> get pinnedNotes => filteredNotes.where((n) => n.isPinned).toList();
  List<NoteModel> get unpinnedNotes => filteredNotes.where((n) => !n.isPinned).toList();

  int get allNotesCount => _notes.length;
  int get pinnedNotesCount => _notes.where((n) => n.isPinned).length;
  int get studentNotesCount => _notes.where((n) => n.type == 'student').length;
  int get groupNotesCount => _notes.where((n) => n.type == 'group').length;
  int get classNotesCount => _notes.where((n) => n.type == 'group' || n.type == 'student').length;
  int get generalNotesCount => _notes.where((n) => n.type == 'general' || (n.type != 'group' && n.type != 'student')).length;

  Future<void> loadNotes({bool silent = false}) async {
    if (!silent) {
      _loading = true;
      _error = null;
      notifyListeners();
    }

    try {
      _notes = await _noteRepo.getAll();
      _loading = false;
      notifyListeners();
    } catch (e) {
      _loading = false;
      _error = e.toString();
      notifyListeners();
    }
  }

  void setCategory(String category) {
    if (_activeCategory != category) {
      _activeCategory = category;
      notifyListeners();
    }
  }

  void setFilterStudent(String? studentId) {
    if (_selectedStudentId != studentId) {
      _selectedStudentId = studentId;
      if (studentId != null) {
        _selectedGroupId = null;
        if (_activeCategory == 'general' || _activeCategory == 'group') {
          _activeCategory = 'all';
        }
      }
      notifyListeners();
    }
  }

  void setFilterGroup(String? groupId) {
    if (_selectedGroupId != groupId) {
      _selectedGroupId = groupId;
      if (groupId != null) {
        _selectedStudentId = null;
        if (_activeCategory == 'general' || _activeCategory == 'student') {
          _activeCategory = 'all';
        }
      }
      notifyListeners();
    }
  }

  void setFilterTag(String? tag) {
    if (_selectedTag != tag) {
      _selectedTag = tag;
      notifyListeners();
    }
  }

  void resetFilters() {
    _activeCategory = 'all';
    _selectedStudentId = null;
    _selectedGroupId = null;
    _selectedTag = null;
    _searchQuery = '';
    notifyListeners();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  Future<bool> addNote(NoteModel note) async {
    try {
      await _noteRepo.insert(note);
      _notes.insert(0, note);
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateNote(NoteModel note) async {
    try {
      await _noteRepo.update(note);
      final idx = _notes.indexWhere((n) => n.id == note.id);
      if (idx != -1) {
        _notes[idx] = note;
        notifyListeners();
      } else {
        await loadNotes(silent: true);
      }
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteNote(String id) async {
    try {
      await _noteRepo.delete(id);
      _notes.removeWhere((n) => n.id == id);
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> togglePin(String id) async {
    try {
      final index = _notes.indexWhere((n) => n.id == id);
      if (index != -1) {
        final note = _notes[index];
        final updated = note.copyWith(isPinned: !note.isPinned);
        _notes[index] = updated;
        notifyListeners();
        await _noteRepo.update(updated);
      }
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }
}
