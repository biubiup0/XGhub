// SPDX-License-Identifier: Apache-2.0
/*
 * Copyright (c) 2023 Huawei Device Co., Ltd. All rights reserved.
 Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the.
 */


/**
 * TextureUpdateCallback 接口定义了纹理更新回调方法
 */
export interface TextureUpdateCallback {
  onTextureUpdate:(id: number, wid: number, width: number, height: number) => void;
}