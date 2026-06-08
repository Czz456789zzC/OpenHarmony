import relationalStore from '@ohos.data.relationalStore';
import { SensorRecord, AccessLog } from '../model/DeviceModel';

const DB_NAME = 'harmonys.db';
const DB_VERSION = 1;

const SQL_CREATE_SENSOR = `
  CREATE TABLE IF NOT EXISTS sensor_records (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    device_id TEXT NOT NULL,
    value REAL NOT NULL,
    unit TEXT DEFAULT '',
    timestamp INTEGER NOT NULL
  )
`;

const SQL_CREATE_ACCESS_LOG = `
  CREATE TABLE IF NOT EXISTS access_logs (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    time TEXT NOT NULL,
    action TEXT NOT NULL,
    method TEXT NOT NULL,
    status TEXT NOT NULL
  )
`;

export class DatabaseHelper {
  private static instance: DatabaseHelper;
  private store: relationalStore.RdbStore | null = null;

  static getInstance(): DatabaseHelper {
    if (!DatabaseHelper.instance) {
      DatabaseHelper.instance = new DatabaseHelper();
    }
    return DatabaseHelper.instance;
  }

  async init(context: Context): Promise<void> {
    let config: relationalStore.StoreConfig = {
      name: DB_NAME,
      securityLevel: relationalStore.SecurityLevel.S1
    };

    this.store = await relationalStore.getRdbStore(context, config);
    await this.store.executeSql(SQL_CREATE_SENSOR);
    await this.store.executeSql(SQL_CREATE_ACCESS_LOG);

    // 插入模拟温湿度历史数据
    await this.insertMockSensorData();
    await this.insertMockAccessLogs();
  }

  // 插入传感器记录
  async insertSensorRecord(record: SensorRecord): Promise<number> {
    if (!this.store) return -1;
    let valueBucket: relationalStore.ValuesBucket = {
      'device_id': record.deviceId,
      'value': record.value,
      'unit': record.unit,
      'timestamp': record.timestamp
    };
    return await this.store.insert('sensor_records', valueBucket);
  }

  // 查询传感器历史数据 (最近24小时)
  async getSensorHistory(deviceId: string, hours: number): Promise<SensorRecord[]> {
    if (!this.store) return [];
    let threshold = Date.now() - hours * 3600000;
    let predicates = new relationalStore.RdbPredicates('sensor_records');
    predicates.equalTo('device_id', deviceId)
      .and()
      .greaterThan('timestamp', threshold)
      .orderByAsc('timestamp');

    let resultSet = await this.store.query(predicates);
    let records: SensorRecord[] = [];
    while (resultSet.goToNextRow()) {
      let record: SensorRecord = {
        id: resultSet.getLong(resultSet.getColumnIndex('id')),
        deviceId: resultSet.getString(resultSet.getColumnIndex('device_id')),
        value: resultSet.getDouble(resultSet.getColumnIndex('value')),
        unit: resultSet.getString(resultSet.getColumnIndex('unit')),
        timestamp: resultSet.getLong(resultSet.getColumnIndex('timestamp'))
      };
      records.push(record);
    }
    resultSet.close();
    return records;
  }

  // 插入门禁日志
  async insertAccessLog(log: AccessLog): Promise<number> {
    if (!this.store) return -1;
    let valueBucket: relationalStore.ValuesBucket = {
      'time': log.time,
      'action': log.action,
      'method': log.method,
      'status': log.status
    };
    return await this.store.insert('access_logs', valueBucket);
  }

  // 获取门禁日志
  async getAccessLogs(limit: number): Promise<AccessLog[]> {
    if (!this.store) return [];
    let predicates = new relationalStore.RdbPredicates('access_logs');
    predicates.orderByDesc('id');

    let resultSet = await this.store.query(predicates);
    let logs: AccessLog[] = [];
    while (resultSet.goToNextRow()) {
      let log: AccessLog = {
        id: resultSet.getLong(resultSet.getColumnIndex('id')),
        time: resultSet.getString(resultSet.getColumnIndex('time')),
        action: resultSet.getString(resultSet.getColumnIndex('action')),
        method: resultSet.getString(resultSet.getColumnIndex('method')),
        status: resultSet.getString(resultSet.getColumnIndex('status'))
      };
      logs.push(log);
    }
    resultSet.close();
    return logs.slice(0, limit);
  }

  // 插入模拟温湿度数据
  private async insertMockSensorData(): Promise<void> {
    let records = await this.getSensorHistory('sensor_temp', 1);
    if (records.length > 0) return; // 已有数据则跳过

    let now = Date.now();
    let baseTemp = 26.5;
    let baseHumidity = 55;
    let mockRecords: SensorRecord[] = [];

    for (let i = 0; i < 24; i++) {
      let timestamp = now - (24 - i) * 3600000 + Math.floor(Math.random() * 600000);
      let tempVar = (Math.random() - 0.5) * 3;
      let humVar = (Math.random() - 0.5) * 10;

      mockRecords.push({
        id: 0, deviceId: 'sensor_temp', value: baseTemp + tempVar, unit: '°C', timestamp: timestamp
      });
      mockRecords.push({
        id: 0, deviceId: 'sensor_humidity', value: baseHumidity + humVar, unit: '%', timestamp: timestamp
      });
    }

    for (let record of mockRecords) {
      await this.insertSensorRecord(record);
    }
  }

  // 插入模拟门禁日志
  private async insertMockAccessLogs(): Promise<void> {
    let logs = await this.getAccessLogs(1);
    if (logs.length > 0) return;

    let mockLogs: AccessLog[] = [
      { id: 0, time: '今天 14:25', action: '门禁已上锁', method: '自动上锁', status: 'success' },
      { id: 0, time: '今天 08:30', action: '门禁已解锁', method: '指纹识别', status: 'success' },
      { id: 0, time: '昨天 22:15', action: '门禁已上锁', method: 'APP远程', status: 'success' },
      { id: 0, time: '昨天 18:00', action: '门禁已解锁', method: '密码开锁', status: 'success' },
      { id: 0, time: '昨天 08:10', action: '门禁已解锁', method: '指纹识别', status: 'success' },
      { id: 0, time: '05/14 23:00', action: '门禁已上锁', method: '自动上锁', status: 'success' },
      { id: 0, time: '05/14 19:30', action: '解锁失败', method: '密码错误', status: 'fail' },
      { id: 0, time: '05/14 19:28', action: '解锁失败', method: '密码错误', status: 'fail' },
    ];

    for (let log of mockLogs) {
      await this.insertAccessLog(log);
    }
  }
}
