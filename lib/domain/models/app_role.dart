enum AppRole {
  systemAdmin('Admin'),
  shiftManager('QA Lead'),
  qualityInspector('QA'),
  floorWorker('Warehouse');

  const AppRole(this.databaseValue);

  final String databaseValue;

  static AppRole fromDatabase(String value) {
    switch (value) {
      case 'manager':
      case 'Admin':
        return AppRole.systemAdmin;
      case 'QA Lead':
        return AppRole.shiftManager;
      case 'inspector':
      case 'QA':
        return AppRole.qualityInspector;
      case 'operator':
      case 'Warehouse':
        return AppRole.floorWorker;
      default:
        throw FormatException('Unsupported application role: $value');
    }
  }
}
