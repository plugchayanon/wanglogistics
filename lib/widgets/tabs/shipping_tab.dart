import 'package:flutter/material.dart';
import '../../models/member.dart';
import '../../screens/shipping_list_screen.dart';

class ShippingTab extends StatelessWidget {
  final Member member;

  const ShippingTab({
    Key? key,
    required this.member,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ShippingListScreen(member: member);
  }
}