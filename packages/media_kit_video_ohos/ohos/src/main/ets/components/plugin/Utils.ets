 // SPDX-License-Identifier: MIT
 // Copyright (c) 2023 Huawei Device Co., Ltd. All rights reserved.


import  deviceInfo  from '@ohos.deviceInfo';
import hilog from '@ohos.hilog';

const TAG = 'Utils';
const DOMAIN = 0x1234;


export class Utils {

  static isEmulator(): boolean {
    try {
      const deviceModel = deviceInfo.productModel.toLowerCase();
      
      return deviceModel.includes('sdk') || 
             deviceModel.includes('emulator') || 
             deviceModel.includes('simulator') 
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'isEmulator error: %{public}s', error instanceof Error ? error.message : String(error));
    }
    return false;
  }
}