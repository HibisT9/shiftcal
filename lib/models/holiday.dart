class Holiday {
  final String dateString; // "yyyy-MM-dd" or "MM-dd" for repeating
  final String name;
  final bool isPublic; // 공휴일(빨간날) 여부
  final bool isLunar; // 음력 여부

  const Holiday({
    required this.dateString,
    required this.name,
    this.isPublic = true,
    this.isLunar = false,
  });

  Map<String, dynamic> toJson() => {
        'dateString': dateString,
        'name': name,
        'isPublic': isPublic,
        'isLunar': isLunar,
      };

  factory Holiday.fromJson(Map<String, dynamic> json) => Holiday(
        dateString: json['dateString'],
        name: json['name'],
        isPublic: json['isPublic'] ?? true,
        isLunar: json['isLunar'] ?? false,
      );
}
