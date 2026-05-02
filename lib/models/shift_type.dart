import 'package:flutter/material.dart';

class ShiftType {
  final String id;
  String name;
  String startTime; // "HH:mm"
  String endTime;   // "HH:mm"
  int colorValue;   // Color.value int

  ShiftType({
    required this.id,
    required this.name,
    required this.startTime,
    required this.endTime,
    required this.colorValue,
  });

  Color get color => Color(colorValue);

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'startTime': startTime,
      'endTime': endTime,
      'colorValue': colorValue,
    };
  }

  factory ShiftType.fromJson(Map<String, dynamic> json) {
    return ShiftType(
      id: json['id'] as String,
      name: json['name'] as String,
      startTime: json['startTime'] as String,
      endTime: json['endTime'] as String,
      colorValue: json['colorValue'] as int,
    );
  }

  ShiftType copyWith({
    String? id,
    String? name,
    String? startTime,
    String? endTime,
    int? colorValue,
  }) {
    return ShiftType(
      id: id ?? this.id,
      name: name ?? this.name,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      colorValue: colorValue ?? this.colorValue,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ShiftType && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() {
    return 'ShiftType(id: $id, name: $name, startTime: $startTime, endTime: $endTime)';
  }
}
