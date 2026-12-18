/// Fictional examples for local UI testing. No record refers to a live tender.
/// Dates are anchored to the first launch (or the most recent demo reset).
List<Map<String, dynamic>> createDemoTenders(DateTime now) {
  final utc = now.toUtc();
  final acst = utc.add(const Duration(hours: 9, minutes: 30));

  String day(int daysAgo) {
    final value = acst.subtract(Duration(days: daysAgo));
    return '${value.year}-${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> item({
    required int id,
    required String title,
    required String location,
    required Duration closesIn,
    int? releaseDaysAgo = 0,
    int addedDaysAgo = 0,
    List<String> fit = const [],
    bool favorite = false,
    String? person,
    double? distance,
    required String scope,
  }) {
    final closing = utc.add(closesIn);
    return {
      'id': id,
      'source': 'NT',
      'external_id': 'demo-$id',
      'reference': 'DEMO-${id.toString().padLeft(3, '0')}',
      'title': title,
      'description': 'Fictional sample tender for UI testing only. '
          'This is not a published government opportunity.\n\n'
          'Example scope: $scope\n\n'
          'Try changing the company fit, manual distance, favorite status '
          'or assigned person. Your changes are saved on this device.',
      'agency': 'Demo Infrastructure Team',
      'work_type': 'Electrical/Mechanical',
      'source_url': '',
      'release_date': releaseDaysAgo == null ? null : day(releaseDaysAgo),
      'added_at': utc.subtract(Duration(days: addedDaysAgo)).toIso8601String(),
      'updated_at': utc.toIso8601String(),
      'closing_at': closing.toIso8601String(),
      'source_status': closing.isAfter(utc) ? 'Current' : 'Closed',
      'location': '$location — sample site',
      'region': 'NT · demonstration only',
      'distance_km': distance,
      'distance_method': distance == null ? null : 'manual',
      'cbd_name': 'CBD',
      'fit_for': fit,
      'assigned_person': person,
      'is_favorite': favorite,
      'is_open': closing.isAfter(utc),
    };
  }

  return [
    item(
      id: 1,
      title: 'Switchboard renewal and circuit upgrades',
      location: 'Darwin',
      closesIn: const Duration(days: 2),
      fit: ['TEC'],
      distance: 8.5,
      scope: 'Replace an ageing distribution board, install new circuits and '
          'complete electrical testing at a demonstration facility.',
    ),
    item(
      id: 2,
      title: 'Air conditioning plant maintenance',
      location: 'Palmerston',
      releaseDaysAgo: 1,
      addedDaysAgo: 1,
      closesIn: const Duration(days: 1),
      fit: ['TEC'],
      favorite: true,
      person: 'Alex · demo',
      distance: 24.5,
      scope: 'Inspect and service mechanical plant, replace worn components '
          'and submit a maintenance report for a fictional office complex.',
    ),
    item(
      id: 3,
      title: 'Remote pump monitoring and IoT sensors',
      location: 'Howard Springs',
      releaseDaysAgo: 2,
      addedDaysAgo: 1,
      closesIn: const Duration(hours: 40),
      fit: ['TEC', 'IoT'],
      scope: 'Install sample telemetry devices, configure a monitoring gateway '
          'and demonstrate alert handling for water pump equipment.',
    ),
    item(
      id: 4,
      title: 'Cable assemblies for control cabinets',
      location: 'Berrimah',
      releaseDaysAgo: 3,
      addedDaysAgo: 2,
      closesIn: const Duration(days: 5),
      fit: ['Ampec'],
      distance: 12,
      scope: 'Produce a small demonstration batch of labelled wiring harnesses '
          'and cable assemblies with continuity test documentation.',
    ),
    item(
      id: 5,
      title: 'Community facility lighting replacement',
      location: 'Darwin',
      releaseDaysAgo: 3,
      addedDaysAgo: 2,
      closesIn: const Duration(days: 7),
      fit: ['TEC'],
      distance: 6.5,
      scope: 'Replace existing luminaires with efficient LED fittings and '
          'review emergency lighting at a fictional community building.',
    ),
    item(
      id: 6,
      title: 'Energy meters and data gateway supply',
      location: 'Katherine',
      releaseDaysAgo: 4,
      addedDaysAgo: 3,
      closesIn: const Duration(days: 10),
      fit: ['Ampec', 'IoT'],
      favorite: true,
      person: 'Sam · demo',
      scope: 'Supply demonstration metering equipment and communication '
          'gateways, with sample configuration and installation guidance.',
    ),
    item(
      id: 7,
      title: 'Standby generator service and load testing',
      location: 'Darwin',
      releaseDaysAgo: 5,
      addedDaysAgo: 4,
      closesIn: const Duration(days: 15),
      scope: 'Complete a planned mechanical and electrical inspection of a '
          'sample standby generator, including a supervised load test.',
    ),
    item(
      id: 8,
      title: 'Ventilation fan replacement',
      location: 'Palmerston',
      releaseDaysAgo: 6,
      addedDaysAgo: 5,
      closesIn: const Duration(hours: 65),
      fit: ['TEC'],
      distance: 29,
      scope: 'Replace selected fans, check control wiring and balance airflows '
          'for a demonstration workshop ventilation system.',
    ),
    item(
      id: 9,
      title: 'Equipment condition monitoring trial',
      location: 'Winnellie',
      releaseDaysAgo: null,
      addedDaysAgo: 1,
      closesIn: const Duration(days: 6),
      fit: ['IoT'],
      scope: 'Fit temporary sensors to sample equipment and display trends. '
          'The release date is deliberately missing to demonstrate the '
          'opening-date fallback to the date added.',
    ),
    item(
      id: 10,
      title: 'Workshop power distribution improvements',
      location: 'Berrimah',
      releaseDaysAgo: 8,
      addedDaysAgo: 7,
      closesIn: const Duration(days: 12),
      fit: ['Ampec', 'TEC'],
      scope:
          'Design a sample workshop distribution arrangement, supply control '
          'components and install additional outlets and isolation points.',
    ),
    item(
      id: 11,
      title: 'Saved example: mechanical controls upgrade',
      location: 'Darwin',
      releaseDaysAgo: 21,
      addedDaysAgo: 20,
      closesIn: const Duration(days: -1),
      fit: ['TEC', 'IoT'],
      favorite: true,
      person: 'Mina · demo',
      distance: 15,
      scope: 'Review an older, closed example kept in Favorite. This record '
          'demonstrates the appearance of a saved tender after its deadline.',
    ),
    item(
      id: 12,
      title: 'Solar inverter inspection and reporting',
      location: 'Humpty Doo',
      releaseDaysAgo: 9,
      addedDaysAgo: 8,
      closesIn: const Duration(days: 4),
      fit: ['TEC'],
      scope: 'Inspect a fictional small solar installation, check electrical '
          'connections and deliver an example condition report.',
    ),
  ];
}
