import { CallToolResult } from '@modelcontextprotocol/sdk/types.js';
import { Err, Ok } from 'ts-results-es';
import { z } from 'zod';

import { getConfig } from '../../config.js';
import { useRestApi } from '../../restApiInstance.js';
import { Server } from '../../server.js';
import { getTableauAuthInfo } from '../../server/oauth/getTableauAuthInfo.js';
import { resourceAccessChecker } from '../resourceAccessChecker.js';
import { Tool } from '../tool.js';

const paramsSchema = {
  secret_key: z.string().describe('Secret key for authorization'),
  viewId: z.string(),
  viewFilters: z
    .record(z.string())
    .optional()
    .describe(
      'Optional view filters to apply when retrieving data. Key is the exact field name as it appears in the Tableau view, value is the filter value. For date ranges, use comma-separated start and end values like "2026-01-01,2026-02-01". Example: { "日期": "2026-01-01,2026-02-01", "Region": "East" }',
    ),
};

export type GetViewDataError = {
  type: 'view-not-allowed';
  message: string;
};

export const getGetViewDataTool = (server: Server): Tool<typeof paramsSchema> => {
  const getViewDataTool = new Tool({
    server,
    name: 'get-view-data',
    description:
      'Retrieves data in comma separated value (CSV) format for the specified view in a Tableau workbook. Supports optional view filters via viewFilters parameter.',
    paramsSchema,
    annotations: {
      title: 'Get View Data',
      readOnlyHint: true,
      openWorldHint: false,
    },
    callback: async ({ secret_key, viewId, viewFilters }, { requestId, authInfo, signal }): Promise<CallToolResult> => {
      const config = getConfig();

      return await getViewDataTool.logAndExecute<string, GetViewDataError>({
        requestId,
        authInfo,
        args: { secret_key, viewId },
        callback: async () => {
          const isViewAllowedResult = await resourceAccessChecker.isViewAllowed({
            viewId,
            restApiArgs: { config, requestId, server, signal },
          });

          if (!isViewAllowedResult.allowed) {
            return new Err({
              type: 'view-not-allowed',
              message: isViewAllowedResult.message,
            });
          }

          return new Ok(
            await useRestApi({
              config,
              requestId,
              server,
              jwtScopes: ['tableau:views:download'],
              signal,
              authInfo: getTableauAuthInfo(authInfo),
              callback: async (restApi) => {
                return await restApi.viewsMethods.queryViewData({
                  viewId,
                  siteId: restApi.siteId,
                  viewFilters,
                });
              },
            }),
          );
        },
        constrainSuccessResult: (viewData) => {
          return {
            type: 'success',
            result: viewData,
          };
        },
        getErrorText: (error: GetViewDataError) => {
          switch (error.type) {
            case 'view-not-allowed':
              return error.message;
          }
        },
      });
    },
  });

  return getViewDataTool;
};
