/// Model สำหรับข้อมูล QC ที่รอดำเนินการ
class QcItem {
  final String memCode;
  final String memName;
  final String route;
  final int soAmount;
  final List<String> soList;

  QcItem({
    required this.memCode,
    required this.memName,
    required this.route,
    required this.soAmount,
    required this.soList,
  });

  /// สร้าง QcItem จาก JSON
  factory QcItem.fromJson(Map<String, dynamic> json) {
    return QcItem(
      memCode: json['mem_code']?.toString() ?? '',
      memName: json['mem_name']?.toString() ?? '',
      route: json['route']?.toString() ?? '',
      soAmount: int.tryParse(json['SO_amount']?.toString() ?? '0') ?? 0,
      soList: (json['SO_list'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
    );
  }

  /// แปลง QcItem เป็น JSON
  Map<String, dynamic> toJson() {
    return {
      'mem_code': memCode,
      'mem_name': memName,
      'route': route,
      'SO_amount': soAmount,
      'SO_list': soList,
    };
  }

  @override
  String toString() {
    return 'QcItem(memCode: $memCode, memName: $memName, route: $route, soAmount: $soAmount)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is QcItem &&
        other.memCode == memCode &&
        other.route == route;
  }

  @override
  int get hashCode => memCode.hashCode ^ route.hashCode;
}
