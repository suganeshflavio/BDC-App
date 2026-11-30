class ChurchBranch {
  final int id;
  final String name;
  final String branchName;
  final String displayName;
  final String address;
  final String churchAddress;
  final String city;
  final String? state;
  final String? postalCode;
  final String contactNumber;
  final String phone;
  final String mapUrl;
  final bool isMain;
  final int position;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ChurchBranch({
    required this.id,
    this.name = '',
    this.branchName = '',
    this.displayName = '',
    this.address = '',
    this.churchAddress = '',
    this.city = '',
    this.state,
    this.postalCode,
    this.contactNumber = '',
    this.phone = '',
    this.mapUrl = '',
    this.isMain = false,
    this.position = 0,
    this.createdAt,
    this.updatedAt,
  });

  factory ChurchBranch.fromJson(Map<String, dynamic> json) {
    String? optionalString(dynamic value) {
      final str = value?.toString().trim();
      return (str == null || str.isEmpty) ? null : str;
    }

    int parseInt(dynamic value) {
      if (value is int) return value;
      return int.tryParse(value?.toString() ?? '') ?? 0;
    }

    DateTime? parseDate(dynamic value) {
      if (value == null) return null;
      return DateTime.tryParse(value.toString());
    }

    return ChurchBranch(
      id: parseInt(json['id']),
      name: (json['name'] as String?)?.trim() ?? '',
      branchName: (json['branch_name'] as String?)?.trim() ?? '',
      displayName: (json['display_name'] as String?)?.trim() ?? '',
      address: (json['address'] as String?)?.trim() ?? '',
      churchAddress: (json['church_address'] as String?)?.trim() ?? '',
      city: (json['city'] as String?)?.trim() ?? '',
      state: optionalString(json['state']),
      postalCode: optionalString(json['postal_code']),
      contactNumber: (json['contact_number'] as String?)?.trim() ?? '',
      phone: (json['phone'] as String?)?.trim() ?? '',
      mapUrl: (json['map_url'] as String?)?.trim() ?? '',
      isMain: json['is_main'] == true,
      position: parseInt(json['position']),
      createdAt: parseDate(json['created_at']),
      updatedAt: parseDate(json['updated_at']),
    );
  }

  /// Best display title for the branch card.
  String get title {
    if (displayName.isNotEmpty) return displayName;
    if (branchName.isNotEmpty) return branchName;
    return name;
  }

  /// Primary street/church address string.
  String get effectiveAddress =>
      churchAddress.isNotEmpty ? churchAddress : address;

  /// Primary phone number string.
  String get effectivePhone =>
      contactNumber.isNotEmpty ? contactNumber : phone;

  /// Combined city, state, and postal code line.
  String get locationLine {
    final parts = <String>[
      if (city.isNotEmpty) city,
      if (state != null && state!.isNotEmpty) state!,
      if (postalCode != null && postalCode!.isNotEmpty) postalCode!,
    ];
    return parts.join(', ');
  }

  /// Full readable address avoiding duplicate consecutive city/address strings.
  String get fullAddress {
    final primary = effectiveAddress;
    final location = locationLine;
    if (primary.isEmpty) return location;
    if (location.isEmpty) return primary;
    if (primary.toLowerCase() == location.toLowerCase()) return primary;
    if (primary.toLowerCase().contains(location.toLowerCase())) return primary;
    return '$primary, $location';
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'branch_name': branchName,
      'display_name': displayName,
      'address': address,
      'church_address': churchAddress,
      'city': city,
      'state': state,
      'postal_code': postalCode,
      'contact_number': contactNumber,
      'phone': phone,
      'map_url': mapUrl,
      'is_main': isMain,
      'position': position,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }
}

class AboutUs {
  final int id;
  final String churchName;
  final String ministryName;
  final String description;
  final String contactNumber;
  final List<ChurchBranch> branches;

  AboutUs({
    required this.id,
    required this.churchName,
    required this.ministryName,
    required this.description,
    required this.contactNumber,
    this.branches = const [],
  });

  factory AboutUs.fromJson(Map<String, dynamic> json) {
    final rawBranches = json['branches'] as List<dynamic>? ?? const [];
    final parsedBranches = rawBranches
        .whereType<Map<String, dynamic>>()
        .map(ChurchBranch.fromJson)
        .toList()
      ..sort((a, b) {
        final posCompare = a.position.compareTo(b.position);
        if (posCompare != 0) return posCompare;
        if (a.isMain == b.isMain) return a.id.compareTo(b.id);
        return a.isMain ? -1 : 1;
      });

    return AboutUs(
      id: json['id'] as int? ?? 0,
      churchName: (json['church_name'] as String?)?.trim() ?? '',
      ministryName: (json['ministry_name'] as String?)?.trim() ?? '',
      description: (json['description'] as String?)?.trim() ?? '',
      contactNumber: (json['contact_number'] as String?)?.trim() ?? '',
      branches: parsedBranches,
    );
  }

  factory AboutUs.empty() {
    return AboutUs(
      id: 0,
      churchName: '',
      ministryName: '',
      description: '',
      contactNumber: '',
      branches: const [],
    );
  }

  bool get isEmpty =>
      churchName.isEmpty &&
      ministryName.isEmpty &&
      description.isEmpty &&
      contactNumber.isEmpty &&
      branches.isEmpty;

  bool get isNotEmpty => !isEmpty;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'church_name': churchName,
      'ministry_name': ministryName,
      'description': description,
      'contact_number': contactNumber,
      'branches': branches.map((b) => b.toJson()).toList(),
    };
  }
}
