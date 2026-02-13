import { RowDataPacket } from 'mysql2/promise';

import { getDatabasePool } from '../database/database.js';

interface AuthorizationRecord extends RowDataPacket {
  id: number;
  secret_key: string;
  site: string;
  is_del: number;
}

export class AuthorizationError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'AuthorizationError';
  }
}

export async function validateSecretKey(secretKey: string, siteName: string): Promise<boolean> {
  // 只检查 secret_key，允许 siteName 为空字符串（代表空站点）
  if (!secretKey) {
    throw new AuthorizationError('secret_key is required');
  }

  try {
    const pool = getDatabasePool();
    const [rows] = await pool.query<AuthorizationRecord[]>(
      'SELECT id, secret_key, site, is_del FROM mcp_secret_key_tableau WHERE secret_key = ? AND site = ? AND is_del = 0',
      [secretKey, siteName],
    );

    if (rows.length === 0) {
      throw new AuthorizationError('Access denied: Invalid secret_key or site_name');
    }

    return true;
  } catch (error) {
    if (error instanceof AuthorizationError) {
      throw error;
    }
    throw new AuthorizationError(`Authorization check failed: ${error instanceof Error ? error.message : String(error)}`);
  }
}
