import 'package:cloud_firestore/cloud_firestore.dart';

class Pickup {
  final String memNo;
  final String shipmentNo;
  final String memImg;
  final String memCode;
  final String memName;
  final String memRoute;
  final String memDaystart;
  final String memDayend;
  final String memTime;
  final String memAddress;
  final String memAddress1;
  final String memAddress2;
  final String lgSet;
  final String lgBox;
  final String lgStdate;
  final String lgSttime;
  final String memSale;
  final String memQc;
  final String memPack;
  final String memLogistic;
  final String lastDship;
  final String lastTship;
  final String memPhoneshop;
  final String memOwner;
  final String memOwnermobile;
  final String memPharma;
  final String memPharmamobile;
  final int invoice;
  final String status; // เพิ่มฟิลด์สถานะ: pending, processing, shipped
  final String? originalDateKey; // เก็บวันที่เดิมของข้อมูลเพื่อใช้ในการบันทึก
  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  Pickup({
    required this.memNo,
    required this.shipmentNo,
    required this.memImg,
    required this.memCode,
    required this.memName,
    required this.memRoute,
    required this.memDaystart,
    required this.memDayend,
    required this.memTime,
    required this.memAddress,
    required this.memAddress1,
    required this.memAddress2,
    required this.lgSet,
    required this.lgBox,
    required this.lgStdate,
    required this.lgSttime,
    required this.memSale,
    required this.memQc,
    required this.memPack,
    required this.memLogistic,
    required this.lastDship,
    required this.lastTship,
    required this.memPhoneshop,
    required this.memOwner,
    required this.memOwnermobile,
    required this.memPharma,
    required this.memPharmamobile,
    required this.invoice,
    this.status = 'pending', // ค่าเริ่มต้นเป็น pending
    this.originalDateKey, // วันที่เดิมของข้อมูล
    this.createdAt,
    this.updatedAt,
  });

  // Create from JSON (API response)
  factory Pickup.fromJson(Map<String, dynamic> json) {
    final shipmentNo = json['Shipment_No']?.toString() ?? '';
    print('🔄 Pickup.fromJson for ${json['mem_code']}:');
    print('   Raw JSON Shipment_No: "${json['Shipment_No']}"');
    print('   Processed shipmentNo: "$shipmentNo"');

    return Pickup(
      memNo: json['mem_no']?.toString() ?? '',
      shipmentNo: shipmentNo,
      memImg: json['mem_img']?.toString() ?? '',
      memCode: json['mem_code']?.toString() ?? '',
      memName: json['mem_name']?.toString() ?? '',
      memRoute: json['mem_route']?.toString() ?? '',
      memDaystart: json['mem_daystart']?.toString() ?? '',
      memDayend: json['mem_dayend']?.toString() ?? '',
      memTime: json['mem_time']?.toString() ?? '',
      memAddress: json['mem_address']?.toString() ?? '',
      memAddress1: json['mem_address1']?.toString() ?? '',
      memAddress2: json['mem_address2']?.toString() ?? '',
      lgSet: json['lg_set']?.toString() ?? '',
      lgBox: json['lg_box']?.toString() ?? '',
      lgStdate: json['lg_stdate']?.toString() ?? '',
      lgSttime: json['lg_sttime']?.toString() ?? '',
      memSale: json['mem_sale']?.toString() ?? '',
      memQc: json['mem_qc']?.toString() ?? '',
      memPack: json['mem_pack']?.toString() ?? '',
      memLogistic: json['mem_logistic']?.toString() ?? '',
      lastDship: json['last_Dship']?.toString() ?? '',
      lastTship: json['last_Tship']?.toString() ?? '',
      memPhoneshop: json['mem_phoneshop']?.toString() ?? '',
      memOwner: json['mem_owner']?.toString() ?? '',
      memOwnermobile: json['mem_ownermobile']?.toString() ?? '',
      memPharma: json['mem_pharma']?.toString() ?? '',
      memPharmamobile: json['mem_pharmamobile']?.toString() ?? '',
      invoice: json['invoice'] is int
          ? json['invoice']
          : int.tryParse(json['invoice']?.toString() ?? '0') ?? 0,
      status: json['status']?.toString() ?? 'pending',
      originalDateKey: json['originalDateKey']?.toString(), // วันที่เดิมของข้อมูล (ถ้ามี)
      createdAt: Timestamp.now(),
      updatedAt: Timestamp.now(),
    );
  }

  // Create from Firestore document
  factory Pickup.fromFirestore(Map<String, dynamic> data) {
    return Pickup(
      memNo: data['mem_no']?.toString() ?? '',
      shipmentNo: data['Shipment_No']?.toString() ?? '',
      memImg: data['mem_img']?.toString() ?? '',
      memCode: data['mem_code']?.toString() ?? '',
      memName: data['mem_name']?.toString() ?? '',
      memRoute: data['mem_route']?.toString() ?? '',
      memDaystart: data['mem_daystart']?.toString() ?? '',
      memDayend: data['mem_dayend']?.toString() ?? '',
      memTime: data['mem_time']?.toString() ?? '',
      memAddress: data['mem_address']?.toString() ?? '',
      memAddress1: data['mem_address1']?.toString() ?? '',
      memAddress2: data['mem_address2']?.toString() ?? '',
      lgSet: data['lg_set']?.toString() ?? '',
      lgBox: data['lg_box']?.toString() ?? '',
      lgStdate: data['lg_stdate']?.toString() ?? '',
      lgSttime: data['lg_sttime']?.toString() ?? '',
      memSale: data['mem_sale']?.toString() ?? '',
      memQc: data['mem_qc']?.toString() ?? '',
      memPack: data['mem_pack']?.toString() ?? '',
      memLogistic: data['mem_logistic']?.toString() ?? '',
      lastDship: data['last_Dship']?.toString() ?? '',
      lastTship: data['last_Tship']?.toString() ?? '',
      memPhoneshop: data['mem_phoneshop']?.toString() ?? '',
      memOwner: data['mem_owner']?.toString() ?? '',
      memOwnermobile: data['mem_ownermobile']?.toString() ?? '',
      memPharma: data['mem_pharma']?.toString() ?? '',
      memPharmamobile: data['mem_pharmamobile']?.toString() ?? '',
      invoice: data['invoice'] ?? 0,
      status: data['status']?.toString() ?? 'pending',
      originalDateKey: data['dateKey']?.toString() ?? data['originalDateKey']?.toString(), // ใช้ dateKey หรือ originalDateKey
      createdAt: data['createdAt'] as Timestamp?,
      updatedAt: data['updatedAt'] as Timestamp?,
    );
  }

  // Convert to Firestore document
  Map<String, dynamic> toFirestore() {
    return {
      'mem_no': memNo,
      'Shipment_No': shipmentNo,
      'mem_img': memImg,
      'mem_code': memCode,
      'mem_name': memName,
      'mem_route': memRoute,
      'mem_daystart': memDaystart,
      'mem_dayend': memDayend,
      'mem_time': memTime,
      'mem_address': memAddress,
      'mem_address1': memAddress1,
      'mem_address2': memAddress2,
      'lg_set': lgSet,
      'lg_box': lgBox,
      'lg_stdate': lgStdate,
      'lg_sttime': lgSttime,
      'mem_sale': memSale,
      'mem_qc': memQc,
      'mem_pack': memPack,
      'mem_logistic': memLogistic,
      'last_Dship': lastDship,
      'last_Tship': lastTship,
      'mem_phoneshop': memPhoneshop,
      'mem_owner': memOwner,
      'mem_ownermobile': memOwnermobile,
      'mem_pharma': memPharma,
      'mem_pharmamobile': memPharmamobile,
      'invoice': invoice,
      'status': status,
      'createdAt': createdAt ?? Timestamp.now(),
      'updatedAt': updatedAt ?? Timestamp.now(),
    };
  }

  // Convert to Firestore document without Shipment_No (for updates)
  Map<String, dynamic> toFirestoreWithoutShipmentNo() {
    final data = toFirestore();
    final originalShipmentNo = data['Shipment_No'];
    data.remove('Shipment_No');
    print('🔧 toFirestoreWithoutShipmentNo for $memCode:');
    print('   Original Shipment_No: "$originalShipmentNo"');
    print(
      '   After removal: ${data.containsKey('Shipment_No') ? 'STILL EXISTS!' : 'REMOVED'}',
    );
    return data;
  }

  // Generate unique identifier for incremental updates
  String get incrementalKey => '${lgSet}_${lgBox}';

  // Check if data has changed (for incremental updates)
  bool hasChanged(Pickup other) {
    // เช็คเฉพาะ fields ที่สำคัญ ไม่รวม shipmentNo เพราะต้องการ append
    return lgSet != other.lgSet ||
        lgBox != other.lgBox ||
        memName != other.memName ||
        memAddress != other.memAddress;
  }

  @override
  String toString() {
    return 'Pickup(memCode: $memCode, memName: $memName, shipmentNo: $shipmentNo, lgSet: $lgSet, lgBox: $lgBox)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Pickup &&
        other.memCode == memCode &&
        other.incrementalKey == incrementalKey;
  }

  @override
  int get hashCode => memCode.hashCode ^ incrementalKey.hashCode;
}
