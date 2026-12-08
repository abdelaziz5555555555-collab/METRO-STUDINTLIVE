import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'config/library_config.dart';
import 'models/app_models.dart';
import 'services/supabase_api.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MetroStudentLiveApp());
}

class MetroStudentLiveApp extends StatelessWidget {
  const MetroStudentLiveApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: LibraryConfig.libraryName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: LibraryConfig.olivePrimary,
          primary: LibraryConfig.olivePrimary,
          secondary: LibraryConfig.orangeAccent,
          surface: LibraryConfig.warmBeige,
        ),
        scaffoldBackgroundColor: LibraryConfig.olivePrimary,
        appBarTheme: const AppBarTheme(
          backgroundColor: LibraryConfig.oliveDark,
          foregroundColor: LibraryConfig.pureWhite,
          elevation: 0,
        ),
      ),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const StudentRootGate(),
    );
  }
}

class StudentRootGate extends StatefulWidget {
  const StudentRootGate({super.key});

  @override
  State<StudentRootGate> createState() => _StudentRootGateState();
}

class _StudentRootGateState extends State<StudentRootGate> {
  StudentRecord? _student;
  AppSettings _settings = const AppSettings();
  bool _loading = true;
  String? _blockedMsg;

  @override
  void initState() {
    super.initState();
    _initSession();
  }

  Future<void> _initSession() async {
    setState(() {
      _loading = true;
      _blockedMsg = null;
    });
    try {
      final settingsRows = await SupabaseApi.select('app_settings', query: {'id': 'eq.1'});
      if (settingsRows.isNotEmpty) {
        _settings = AppSettings.fromJson(settingsRows.first);
      }
      final prefs = await SharedPreferences.getInstance();
      final savedPhone = prefs.getString('metro_live_phone');
      if (savedPhone != null && savedPhone.isNotEmpty) {
        final rows = await SupabaseApi.select(
          'students',
          query: {'phone': 'eq.$savedPhone'},
        );
        if (rows.isNotEmpty) {
          final stu = StudentRecord.fromJson(rows.first);
          if (stu.isActive) {
            _student = stu;
          } else {
            await prefs.remove('metro_live_phone');
            _blockedMsg = 'تم إيقاف هذا الحساب من قِبل إدارة مكتبة مترو.';
          }
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('metro_live_phone');
    if (mounted) setState(() => _student = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: LibraryConfig.olivePrimary,
        body: Center(
          child: CircularProgressIndicator(color: LibraryConfig.orangeAccent),
        ),
      );
    }

    if (_student == null) {
      return LiveAuthScreen(
        settings: _settings,
        initialBanner: _blockedMsg,
        onLoggedIn: (stu) async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('metro_live_phone', stu.phone);
          if (mounted) setState(() => _student = stu);
        },
      );
    }

    return StudentHomeShell(
      student: _student!,
      settings: _settings,
      onLogout: _logout,
      onRefreshSettings: _initSession,
    );
  }
}

class LiveAuthScreen extends StatefulWidget {
  final AppSettings settings;
  final String? initialBanner;
  final Future<void> Function(StudentRecord student) onLoggedIn;

  const LiveAuthScreen({
    super.key,
    required this.settings,
    required this.onLoggedIn,
    this.initialBanner,
  });

  @override
  State<LiveAuthScreen> createState() => _LiveAuthScreenState();
}

class _LiveAuthScreenState extends State<LiveAuthScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _isRegister = true;
  bool _obscure = true;
  bool _busy = false;
  late String _grade;

  @override
  void initState() {
    super.initState();
    _grade = widget.settings.grades.isNotEmpty
        ? widget.settings.grades.first
        : 'الصف الثالث الثانوي';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _msg(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: Colors.red.shade700),
    );
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final pass = _passCtrl.text.trim();

    if (_isRegister && name.length < 3) {
      _msg('من فضلك اكتب اسم الطالب بشكل صحيح.');
      return;
    }
    if (phone.length < 11 || !phone.startsWith('01')) {
      _msg('اكتب رقم موبايل مصري صحيح (11 رقم يبدأ بـ 01).');
      return;
    }
    if (pass.length < 4) {
      _msg('كلمة السر لازم تكون 4 أرقام أو حروف على الأقل.');
      return;
    }

    setState(() => _busy = true);
    try {
      if (_isRegister) {
        final existing = await SupabaseApi.select(
          'students',
          query: {'phone': 'eq.$phone'},
        );
        if (existing.isNotEmpty) {
          _msg('الرقم ده مسجّل قبل كده، اختار "تسجيل الدخول".');
          setState(() => _busy = false);
          return;
        }
        final created = await SupabaseApi.insert('students', {
          'name': name,
          'phone': phone,
          'grade': _grade,
          'password': pass,
          'is_active': true,
        });
        await widget.onLoggedIn(StudentRecord.fromJson(created));
      } else {
        final rows = await SupabaseApi.select(
          'students',
          query: {'phone': 'eq.$phone'},
        );
        if (rows.isEmpty) {
          _msg('رقم الموبايل غير مسجل، اعمل "حساب جديد".');
          setState(() => _busy = false);
          return;
        }
        final stu = StudentRecord.fromJson(rows.first);
        if (!stu.isActive) {
          _msg('تم إيقاف هذا الحساب من قِبل إدارة مكتبة مترو.');
          setState(() => _busy = false);
          return;
        }
        if (stu.password != pass) {
          _msg('كلمة السر غير صحيحة.');
          setState(() => _busy = false);
          return;
        }
        await widget.onLoggedIn(stu);
      }
    } catch (e) {
      _msg('تأكد من اتصال الإنترنت وحاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LibraryConfig.olivePrimary,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: LibraryConfig.oliveDark,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: LibraryConfig.orangeAccent,
                      width: 2,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.asset(
                      'assets/images/metro_logo.png',
                      width: 92,
                      height: 92,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  widget.settings.libraryName,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: LibraryConfig.pureWhite,
                  ),
                ),
                const Text(
                  LibraryConfig.librarySubtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: LibraryConfig.warmBeige,
                    letterSpacing: 1,
                  ),
                ),
                if (widget.initialBanner != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red.shade700,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      widget.initialBanner!,
                      style: const TextStyle(color: Colors.white),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: LibraryConfig.warmBeige,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: ChoiceChip(
                              label: const Center(child: Text('حساب جديد')),
                              selected: _isRegister,
                              selectedColor: LibraryConfig.olivePrimary,
                              labelStyle: TextStyle(
                                color: _isRegister
                                    ? Colors.white
                                    : LibraryConfig.textDark,
                                fontWeight: FontWeight.bold,
                              ),
                              onSelected: (_) =>
                                  setState(() => _isRegister = true),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ChoiceChip(
                              label: const Center(child: Text('تسجيل الدخول')),
                              selected: !_isRegister,
                              selectedColor: LibraryConfig.olivePrimary,
                              labelStyle: TextStyle(
                                color: !_isRegister
                                    ? Colors.white
                                    : LibraryConfig.textDark,
                                fontWeight: FontWeight.bold,
                              ),
                              onSelected: (_) =>
                                  setState(() => _isRegister = false),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (_isRegister) ...[
                        TextField(
                          controller: _nameCtrl,
                          decoration: InputDecoration(
                            labelText: 'اسم الطالب ثلاثي',
                            prefixIcon: const Icon(Icons.person_outline),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          value: widget.settings.grades.contains(_grade)
                              ? _grade
                              : null,
                          decoration: InputDecoration(
                            labelText: 'المرحلة الدراسية',
                            prefixIcon: const Icon(Icons.school_outlined),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          items: widget.settings.grades
                              .map(
                                (g) => DropdownMenuItem(
                                  value: g,
                                  child: Text(g),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _grade = v);
                          },
                        ),
                        const SizedBox(height: 10),
                      ],
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: 'رقم الموبايل (واتساب)',
                          prefixIcon: const Icon(Icons.phone_android),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _passCtrl,
                        obscureText: _obscure,
                        decoration: InputDecoration(
                          labelText: 'كلمة السر',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: LibraryConfig.orangeAccent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          _busy
                              ? 'جاري الاتصال...'
                              : (_isRegister
                                  ? 'إنشاء الحساب والدخول'
                                  : 'تسجيل الدخول'),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class StudentHomeShell extends StatefulWidget {
  final StudentRecord student;
  final AppSettings settings;
  final VoidCallback onLogout;
  final Future<void> Function() onRefreshSettings;

  const StudentHomeShell({
    super.key,
    required this.student,
    required this.settings,
    required this.onLogout,
    required this.onRefreshSettings,
  });

  @override
  State<StudentHomeShell> createState() => _StudentHomeShellState();
}

class _StudentHomeShellState extends State<StudentHomeShell> {
  int _tab = 0;
  bool _loading = true;
  List<NoteRecord> _notes = [];
  List<TeacherRecord> _teachers = [];
  List<OrderRecord> _orders = [];
  final Map<String, int> _cartQty = {};
  final Map<String, NoteRecord> _cartNotes = {};

  String _selectedGrade = 'الكل';
  String _selectedSubject = 'الكل';
  String _search = '';
  String? _receiptPath;
  final _transferPhoneCtrl = TextEditingController();
  bool _submittingOrder = false;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _transferPhoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        SupabaseApi.select('notes', query: {'order': 'created_at.desc'}),
        SupabaseApi.select('teachers', query: {'order': 'created_at.desc'}),
        SupabaseApi.select(
          'orders',
          query: {
            'student_phone': 'eq.${widget.student.phone}',
            'order': 'created_at.desc',
          },
        ),
      ]);
      if (!mounted) return;
      setState(() {
        _notes = results[0].map(NoteRecord.fromJson).toList();
        _teachers = results[1].map(TeacherRecord.fromJson).toList();
        _orders = results[2].map(OrderRecord.fromJson).toList();
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر تحديث البيانات، تحقق من الإنترنت.')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int get _cartCount => _cartQty.values.fold(0, (a, b) => a + b);

  double get _cartTotal {
    double sum = 0;
    _cartQty.forEach((id, qty) {
      final n = _cartNotes[id];
      if (n != null) sum += n.price * qty;
    });
    return sum;
  }

  void _addToCart(NoteRecord note) {
    setState(() {
      _cartNotes[note.id] = note;
      _cartQty[note.id] = (_cartQty[note.id] ?? 0) + 1;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تمت إضافة "${note.title}" للسلة'),
        backgroundColor: LibraryConfig.oliveDark,
        action: SnackBarAction(
          label: 'عرض السلة',
          textColor: LibraryConfig.orangeAccent,
          onPressed: () => setState(() => _tab = 2),
        ),
      ),
    );
  }

  Future<void> _pickReceipt(ImageSource src) async {
    final file = await ImagePicker().pickImage(source: src, imageQuality: 70);
    if (file != null) setState(() => _receiptPath = file.path);
  }

  Future<void> _submitOrder() async {
    if (_cartQty.isEmpty) return;
    if (_receiptPath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ارفع صورة إيصال فودافون كاش أولًا.')),
      );
      return;
    }
    setState(() => _submittingOrder = true);
    try {
      final rng = Random();
      final orderCode = '#${1000 + rng.nextInt(8999)}';
      final pin = '${1000 + rng.nextInt(8999)}';
      final fileName =
          'receipt_${widget.student.phone}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final receiptUrl = await SupabaseApi.uploadImage(
        bucket: 'receipts',
        file: File(_receiptPath!),
        fileName: fileName,
      );

      final items = _cartQty.entries.map((e) {
        final n = _cartNotes[e.key]!;
        return {
          'note_id': n.id,
          'title': n.title,
          'teacher_name': n.teacherName,
          'quantity': e.value,
          'unit_price': n.price,
        };
      }).toList();

      await SupabaseApi.insert('orders', {
        'order_code': orderCode,
        'pickup_pin': pin,
        'student_name': widget.student.name,
        'student_phone': widget.student.phone,
        'transfer_phone': _transferPhoneCtrl.text.trim().isEmpty
            ? widget.student.phone
            : _transferPhoneCtrl.text.trim(),
        'total_amount': _cartTotal,
        'receipt_url': receiptUrl,
        'status': 'pending',
        'items': items,
      });

      setState(() {
        _cartQty.clear();
        _cartNotes.clear();
        _receiptPath = null;
        _transferPhoneCtrl.clear();
        _tab = 3;
      });
      await _loadAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم إرسال طلبك $orderCode للإدارة! كود الاستلام: $pin'),
            backgroundColor: LibraryConfig.orangeAccent,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ أثناء إرسال الطلب: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _submittingOrder = false);
    }
  }

  Widget _buildUpdateAndAnnouncementBanner() {
    final hasUpdate = widget.settings.updateUrl.isNotEmpty &&
        widget.settings.latestVersion != LibraryConfig.currentAppVersion;
    final hasAnnouncement = widget.settings.announcement.trim().isNotEmpty;

    if (!hasUpdate && !hasAnnouncement) return const SizedBox.shrink();

    return Column(
      children: [
        if (hasUpdate)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: LibraryConfig.orangeAccent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.system_update_rounded, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'يتوفر تحديث جديد (${widget.settings.latestVersion})',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => launchUrl(
                    Uri.parse(widget.settings.updateUrl),
                    mode: LaunchMode.externalApplication,
                  ),
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: LibraryConfig.orangeAccent,
                  ),
                  child: const Text('تحديث الآن'),
                ),
              ],
            ),
          ),
        if (hasAnnouncement)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: LibraryConfig.orangeSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: LibraryConfig.orangeAccent),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.campaign_rounded,
                  color: LibraryConfig.orangeAccent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.settings.announcement,
                    style: const TextStyle(
                      color: LibraryConfig.textDark,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildStore() {
    final grades = ['الكل', ...widget.settings.grades];
    final subjects = ['الكل', ...widget.settings.subjects];
    final filtered = _notes.where((n) {
      if (!n.isAvailable) return false;
      final okG = _selectedGrade == 'الكل' || n.grade == _selectedGrade;
      final okS = _selectedSubject == 'الكل' || n.subject == _selectedSubject;
      final q = _search.trim().toLowerCase();
      final okQ = q.isEmpty ||
          n.title.toLowerCase().contains(q) ||
          n.teacherName.toLowerCase().contains(q);
      return okG && okS && okQ;
    }).toList();

    return RefreshIndicator(
      onRefresh: () async {
        await widget.onRefreshSettings();
        await _loadAll();
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _buildUpdateAndAnnouncementBanner(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'ابحث عن مذكرة أو مدرس...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: grades.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final g = grades[i];
                final sel = g == _selectedGrade;
                return ChoiceChip(
                  label: Text(g),
                  selected: sel,
                  backgroundColor: LibraryConfig.oliveSurface,
                  selectedColor: LibraryConfig.orangeAccent,
                  labelStyle: TextStyle(
                    color: sel ? Colors.white : LibraryConfig.warmBeige,
                    fontSize: 12,
                  ),
                  onSelected: (_) => setState(() => _selectedGrade = g),
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 38,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: subjects.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final s = subjects[i];
                final sel = s == _selectedSubject;
                return FilterChip(
                  label: Text(s),
                  selected: sel,
                  backgroundColor: LibraryConfig.oliveDark,
                  selectedColor: LibraryConfig.warmBeige,
                  labelStyle: TextStyle(
                    color: sel ? LibraryConfig.oliveDark : LibraryConfig.warmBeige,
                    fontSize: 12,
                  ),
                  onSelected: (_) => setState(() => _selectedSubject = s),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(
                child: Text(
                  'لا توجد مذكرات مضافة حاليًا. اسحب للتحديث.',
                  style: TextStyle(color: LibraryConfig.warmBeige),
                ),
              ),
            )
          else
            ...filtered.map(
              (n) => Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: LibraryConfig.warmBeige,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: n.imageUrl.isNotEmpty
                          ? Image.network(
                              n.imageUrl,
                              width: 72,
                              height: 86,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _notePlaceholder(),
                            )
                          : _notePlaceholder(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${n.subject} • ${n.grade}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: LibraryConfig.olivePrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            n.title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: LibraryConfig.textDark,
                            ),
                          ),
                          Text(
                            n.teacherName,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: LibraryConfig.textMuted,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${n.price.toStringAsFixed(0)} ج.م',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: LibraryConfig.oliveDark,
                                ),
                              ),
                              FilledButton.icon(
                                onPressed: () => _addToCart(n),
                                icon: const Icon(
                                  Icons.add_shopping_cart_rounded,
                                  size: 16,
                                ),
                                label: const Text('احجز'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: LibraryConfig.orangeAccent,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _notePlaceholder() => Container(
        width: 72,
        height: 86,
        color: LibraryConfig.olivePrimary,
        child: const Icon(
          Icons.menu_book_rounded,
          color: LibraryConfig.warmBeige,
          size: 32,
        ),
      );

  Widget _buildTeachers() {
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: _teachers.isEmpty
          ? ListView(
              children: const [
                SizedBox(height: 120),
                Center(
                  child: Text(
                    'لا يوجد مدرسين مضافين حاليًا.',
                    style: TextStyle(color: LibraryConfig.warmBeige),
                  ),
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _teachers.length,
              itemBuilder: (_, i) {
                final t = _teachers[i];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: LibraryConfig.warmBeige,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: LibraryConfig.textDark,
                        ),
                      ),
                      Text(
                        '${t.subject} • ${t.grade}',
                        style: const TextStyle(
                          color: LibraryConfig.olivePrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text('المواعيد: ${t.schedule}'),
                      Text('المكان: ${t.center}'),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () {
                            final url = Uri.parse(
                              'https://wa.me/${t.whatsappNumber}',
                            );
                            launchUrl(url, mode: LaunchMode.externalApplication);
                          },
                          icon: const Icon(Icons.chat_rounded, size: 17),
                          label: const Text('تواصل واتساب مباشر'),
                          style: FilledButton.styleFrom(
                            backgroundColor: LibraryConfig.orangeAccent,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _buildCart() {
    if (_cartQty.isEmpty) {
      return const Center(
        child: Text(
          'سلة الحجز فاضية حاليًا',
          style: TextStyle(color: LibraryConfig.warmBeige, fontSize: 16),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ..._cartQty.entries.map((e) {
          final n = _cartNotes[e.key]!;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: LibraryConfig.warmBeige,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        n.title,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${n.price.toStringAsFixed(0)} × ${e.value} = ${(n.price * e.value).toStringAsFixed(0)} ج.م',
                        style: const TextStyle(color: LibraryConfig.olivePrimary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => setState(() {
                    if (e.value <= 1) {
                      _cartQty.remove(e.key);
                      _cartNotes.remove(e.key);
                    } else {
                      _cartQty[e.key] = e.value - 1;
                    }
                  }),
                  icon: const Icon(Icons.remove_circle_outline,
                      color: LibraryConfig.orangeAccent),
                ),
                Text('${e.value}', style: const TextStyle(fontWeight: FontWeight.bold)),
                IconButton(
                  onPressed: () => setState(() => _cartQty[e.key] = e.value + 1),
                  icon: const Icon(Icons.add_circle_outline,
                      color: LibraryConfig.olivePrimary),
                ),
              ],
            ),
          );
        }),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: LibraryConfig.orangeSoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'حوّل ${_cartTotal.toStringAsFixed(0)} ج.م فودافون كاش على:',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.settings.vodafoneCash,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: LibraryConfig.oliveDark,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: widget.settings.vodafoneCash),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم نسخ رقم فودافون كاش')),
                      );
                    },
                    icon: const Icon(Icons.copy, color: LibraryConfig.orangeAccent),
                    label: const Text('نسخ'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _transferPhoneCtrl,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            labelText: 'الرقم المُحوَّل منه (اختياري)',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: LibraryConfig.warmBeige,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              if (_receiptPath != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.file(
                    File(_receiptPath!),
                    height: 160,
                    fit: BoxFit.cover,
                  ),
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickReceipt(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('صورة الإيصال'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickReceipt(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('تصوير'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _submittingOrder ? null : _submitOrder,
          style: FilledButton.styleFrom(
            backgroundColor: LibraryConfig.orangeAccent,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 15),
          ),
          child: Text(
            _submittingOrder
                ? 'جاري رفع الإيصال وإرسال الطلب...'
                : 'تأكيد وإرسال الطلب (${_cartTotal.toStringAsFixed(0)} ج.م)',
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  Widget _buildOrders() {
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: _orders.isEmpty
          ? ListView(
              children: const [
                SizedBox(height: 120),
                Center(
                  child: Text(
                    'لا توجد طلبات مسجلة حتى الآن.',
                    style: TextStyle(color: LibraryConfig.warmBeige),
                  ),
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _orders.length,
              itemBuilder: (_, i) {
                final o = _orders[i];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: LibraryConfig.warmBeige,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'طلب ${o.orderCode}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Chip(
                            label: Text(
                              o.arabicStatus,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                              ),
                            ),
                            backgroundColor: o.status == 'rejected'
                                ? Colors.red.shade700
                                : (o.status == 'confirmed' ||
                                        o.status == 'ready')
                                    ? LibraryConfig.olivePrimary
                                    : LibraryConfig.orangeAccent,
                          ),
                        ],
                      ),
                      if (o.pickupSchedule.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: LibraryConfig.orangeSoft,
                            borderRadius: BorderRadius.circular(10),
                            border:
                                Border.all(color: LibraryConfig.orangeAccent),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.event_available_rounded,
                                color: LibraryConfig.orangeAccent,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'موعد الاستلام: ${o.pickupSchedule}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: LibraryConfig.textDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (o.adminNote.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'ملاحظة الإدارة: ${o.adminNote}',
                          style: const TextStyle(color: LibraryConfig.textMuted),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('كود الاستلام السري (PIN):'),
                            Text(
                              o.pickupPin,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: LibraryConfig.orangeAccent,
                                letterSpacing: 2,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...o.items.map(
                        (it) => Text(
                          '• ${it['title']} (×${it['quantity']})',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'الإجمالي: ${o.totalAmount.toStringAsFixed(0)} ج.م',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: LibraryConfig.oliveDark,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['متجر المذكرات', 'دليل المدرسين', 'سلة الحجز', 'طلباتي'];
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/images/metro_logo.png',
                width: 34,
                height: 34,
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titles[_tab], style: const TextStyle(fontSize: 16)),
                Text(
                  widget.student.name,
                  style: const TextStyle(
                    fontSize: 11,
                    color: LibraryConfig.warmBeige,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _loadAll,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث',
          ),
          IconButton(
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'تسجيل الخروج',
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child:
                  CircularProgressIndicator(color: LibraryConfig.orangeAccent),
            )
          : [_buildStore(), _buildTeachers(), _buildCart(), _buildOrders()][_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        backgroundColor: LibraryConfig.oliveDark,
        indicatorColor: LibraryConfig.orangeAccent.withAlpha(45),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.menu_book_outlined, color: LibraryConfig.warmBeige),
            selectedIcon:
                Icon(Icons.menu_book, color: LibraryConfig.orangeAccent),
            label: 'المذكرات',
          ),
          const NavigationDestination(
            icon: Icon(Icons.school_outlined, color: LibraryConfig.warmBeige),
            selectedIcon: Icon(Icons.school, color: LibraryConfig.orangeAccent),
            label: 'المدرسين',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _cartCount > 0,
              backgroundColor: LibraryConfig.orangeAccent,
              label: Text('$_cartCount'),
              child: const Icon(
                Icons.shopping_cart_outlined,
                color: LibraryConfig.warmBeige,
              ),
            ),
            selectedIcon: Badge(
              isLabelVisible: _cartCount > 0,
              backgroundColor: LibraryConfig.orangeAccent,
              label: Text('$_cartCount'),
              child: const Icon(
                Icons.shopping_cart,
                color: LibraryConfig.orangeAccent,
              ),
            ),
            label: 'السلة',
          ),
          const NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined,
                color: LibraryConfig.warmBeige),
            selectedIcon:
                Icon(Icons.receipt_long, color: LibraryConfig.orangeAccent),
            label: 'طلباتي',
          ),
        ],
      ),
    );
  }
}
