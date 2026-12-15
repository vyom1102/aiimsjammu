import 'package:hive/hive.dart';
part 'DataVersionLocalModel.g.dart';

@HiveType(typeId: 113)
class DataVersionLocalModel extends HiveObject{
  @HiveField(0)
  Map<String, dynamic> responseBody;

  DataVersionLocalModel({required this.responseBody});
}
