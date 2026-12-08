class AppSettings {
  final String libraryName;
  final String vodafoneCash;
  final String whatsappNumber;
  final String announcement;
  final String latestVersion;
  final String updateUrl;
  final List<String> grades;
  final List<String> subjects;

  const AppSettings({
    this.libraryName = 'مكتبة مترو',
    this.vodafoneCash = '01015055912',
    this.whatsappNumber = '201015055912',
    this.announcement = '',
    this.latestVersion = '2.0.0',
    this.updateUrl = '',
    this.grades = const [
      'الصف الثالث الثانوي',
      'الصف الثاني الثانوي',
      'الصف الأول الثانوي',
      'المرحلة الإعدادية',
      'الجامعة',
    ],
    this.subjects = const [
      'الفيزياء',
      'الكيمياء',
      'الرياضيات',
      'اللغة العربية',
      'اللغة الإنجليزية',
      'الأحياء',
    ],
  });

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawGrades = (json['grades'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        const ['الصف الثالث الثانوي', 'الصف الثاني الثانوي', 'الصف الأول الثانوي'];
    final rawSubjects = (json['subjects'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        const ['الفيزياء', 'الكيمياء', 'الرياضيات', 'اللغة العربية'];
    return AppSettings(
      libraryName: json['library_name']?.toString() ?? 'مكتبة مترو',
      vodafoneCash: json['vodafone_cash']?.toString() ?? '01015055912',
      whatsappNumber: json['whatsapp_number']?.toString() ?? '201015055912',
      announcement: json['announcement']?.toString() ?? '',
      latestVersion: json['latest_version']?.toString() ?? '2.0.0',
      updateUrl: json['update_url']?.toString() ?? '',
      grades: rawGrades,
      subjects: rawSubjects,
    );
  }
}

class StudentRecord {
  final String id;
  final String name;
  final String phone;
  final String grade;
  final String password;
  final bool isActive;

  const StudentRecord({
    required this.id,
    required this.name,
    required this.phone,
    required this.grade,
    required this.password,
    required this.isActive,
  });

  factory StudentRecord.fromJson(Map<String, dynamic> json) {
    return StudentRecord(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      grade: json['grade']?.toString() ?? '',
      password: json['password']?.toString() ?? '',
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class TeacherRecord {
  final String id;
  final String name;
  final String subject;
  final String grade;
  final String schedule;
  final String center;
  final String whatsappNumber;

  const TeacherRecord({
    required this.id,
    required this.name,
    required this.subject,
    required this.grade,
    required this.schedule,
    required this.center,
    required this.whatsappNumber,
  });

  factory TeacherRecord.fromJson(Map<String, dynamic> json) {
    return TeacherRecord(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      subject: json['subject']?.toString() ?? '',
      grade: json['grade']?.toString() ?? '',
      schedule: json['schedule']?.toString() ?? '',
      center: json['center']?.toString() ?? '',
      whatsappNumber: json['whatsapp_number']?.toString() ?? '',
    );
  }
}

class NoteRecord {
  final String id;
  final String title;
  final String subject;
  final String grade;
  final String teacherName;
  final double price;
  final int stockCount;
  final String description;
  final String pagesInfo;
  final String imageUrl;
  final bool isAvailable;

  const NoteRecord({
    required this.id,
    required this.title,
    required this.subject,
    required this.grade,
    required this.teacherName,
    required this.price,
    required this.stockCount,
    required this.description,
    required this.pagesInfo,
    required this.imageUrl,
    required this.isAvailable,
  });

  factory NoteRecord.fromJson(Map<String, dynamic> json) {
    return NoteRecord(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      subject: json['subject']?.toString() ?? '',
      grade: json['grade']?.toString() ?? '',
      teacherName: json['teacher_name']?.toString() ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0,
      stockCount: (json['stock_count'] as num?)?.toInt() ?? 0,
      description: json['description']?.toString() ?? '',
      pagesInfo: json['pages_info']?.toString() ?? '',
      imageUrl: json['image_url']?.toString() ?? '',
      isAvailable: json['is_available'] as bool? ?? true,
    );
  }
}

class OrderRecord {
  final String id;
  final String orderCode;
  final String pickupPin;
  final String studentName;
  final String studentPhone;
  final String transferPhone;
  final double totalAmount;
  final String receiptUrl;
  final String status;
  final String pickupSchedule;
  final String adminNote;
  final List<Map<String, dynamic>> items;
  final String createdAt;

  const OrderRecord({
    required this.id,
    required this.orderCode,
    required this.pickupPin,
    required this.studentName,
    required this.studentPhone,
    required this.transferPhone,
    required this.totalAmount,
    required this.receiptUrl,
    required this.status,
    required this.pickupSchedule,
    required this.adminNote,
    required this.items,
    required this.createdAt,
  });

  String get arabicStatus {
    switch (status) {
      case 'confirmed':
        return 'تم قبول الطلب';
      case 'ready':
        return 'جاهز للاستلام';
      case 'delivered':
        return 'تم الاستلام';
      case 'rejected':
        return 'مرفوض';
      default:
        return 'قيد مراجعة الإيصال';
    }
  }

  factory OrderRecord.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    return OrderRecord(
      id: json['id']?.toString() ?? '',
      orderCode: json['order_code']?.toString() ?? '',
      pickupPin: json['pickup_pin']?.toString() ?? '',
      studentName: json['student_name']?.toString() ?? '',
      studentPhone: json['student_phone']?.toString() ?? '',
      transferPhone: json['transfer_phone']?.toString() ?? '',
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0,
      receiptUrl: json['receipt_url']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending',
      pickupSchedule: json['pickup_schedule']?.toString() ?? '',
      adminNote: json['admin_note']?.toString() ?? '',
      items: rawItems,
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}
