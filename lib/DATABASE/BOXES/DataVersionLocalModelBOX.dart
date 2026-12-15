import 'package:hive/hive.dart';
import '../DATABASEMODEL/DataVersionLocalModel.dart';

class DataVersionLocalModelBOX{
  static Box<DataVersionLocalModel> getData() => Hive.box<DataVersionLocalModel>('AiimsDataVersionLocalModelFile');
}
