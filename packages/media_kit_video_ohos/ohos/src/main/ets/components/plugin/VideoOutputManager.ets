/*
 * Copyright (c) 2023 Huawei Device Co., Ltd. All rights reserved.
 *
 * Licensed under the Apache License, Version2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */


import hilog from '@ohos.hilog';
import { TextureRegistry } from '@ohos/flutter_ohos';
import VideoOutput from './VideoOutput';
import { TextureUpdateCallback } from './TextureUpdateCallback';
import {ArkTSUtils} from "@kit.ArkTS"
/**
 * VideoOutputManager类管理多个VideoOutput实例
 */
export default class VideoOutputManager {
  private static readonly TAG: string = 'VideoOutputManager';
  private videoOutputs: Map<number, VideoOutput> = new Map();
  private textureRegistryReference: TextureRegistry;
  // private lock: Object = new Object();
  private lock = new ArkTSUtils.locks.AsyncLock();
  /**
   * 构造函数
   * @param textureRegistryReference 纹理注册表引用
   */
  constructor(textureRegistryReference: TextureRegistry) {
    this.textureRegistryReference = textureRegistryReference;
    hilog.info(0x0000, VideoOutputManager.TAG, 'VideoOutputManager initialized');
  }

  /**
   * 创建新的视频输出实例
   * @param handle 视频输出句柄
   * @param textureUpdateCallback 纹理更新回调
   */
  public async create(handle: number, textureUpdateCallback: TextureUpdateCallback): Promise<void> {
    await synchronized(this.lock, () => {
      try {
        // HarmonyOS修复：如果已经存在相同handle的VideoOutput实例，先释放旧的实例
        // 这样可以避免内存泄漏，确保旧的SurfaceTextureEntry资源被正确释放
        const existingVideoOutput = this.videoOutputs.get(handle);
        if (existingVideoOutput) {
          hilog.warn(0x0000, VideoOutputManager.TAG, 'VideoOutput already exists for handle: %{public}d, disposing old instance', handle);
          try {
            existingVideoOutput.dispose();
          } catch (disposeError) {
            hilog.error(0x0000, VideoOutputManager.TAG, 'Error disposing existing VideoOutput: %{public}s', (disposeError as Error).toString());
          }
          this.videoOutputs.delete(handle);
        }

        // 创建新的VideoOutput实例
        const videoOutput = new VideoOutput(this.textureRegistryReference, textureUpdateCallback);
        this.videoOutputs.set(handle, videoOutput);
        hilog.info(0x0000, VideoOutputManager.TAG, 'VideoOutput created for handle: %{public}d', handle);
      } catch (error) {
        hilog.error(0x0000, VideoOutputManager.TAG, 'create error: %{public}s', (error as Error).toString());
      }
    });
  }

  /**
   * 设置视频输出表面大小
   * @param handle 视频输出句柄
   * @param width 宽度
   * @param height 高度
   */
  public async setSurfaceSize(handle: number, width: number, height: number): Promise<void> {
   await synchronized(this.lock, () => {
      try {
        const videoOutput = this.videoOutputs.get(handle);
        if (videoOutput) {
          videoOutput.setSurfaceSize(width, height);

          hilog.info(0x0000, VideoOutputManager.TAG, 'Surface size set for handle %{public}d: %{public}d x %{public}d', handle, width, height);
        }
      } catch (error) {
        hilog.error(0x0000, VideoOutputManager.TAG, 'setSurfaceSize error: %{public}s', (error as Error).toString());
      }
    });
  }

  /**
   * 释放视频输出资源
   * @param handle 视频输出句柄
   */
  public async dispose(handle: number): Promise<void> {
    await synchronized(this.lock, () => {
      try {
        const videoOutput = this.videoOutputs.get(handle);
        if (videoOutput) {
          videoOutput.dispose();
          this.videoOutputs.delete(handle);
          hilog.info(0x0000, VideoOutputManager.TAG, 'VideoOutput disposed for handle: %{public}d', handle);
        }
      } catch (error) {
        hilog.error(0x0000, VideoOutputManager.TAG, 'dispose error: %{public}s', (error as Error).toString());
      }
    });
  }
}

/**
 * 简单的同步锁实现
 * @param lock 锁对象
 * @param action 要执行的操作（可以是同步或异步）
 * @returns Promise<void> 确保操作完成后再释放锁
 */
async function synchronized(lock: ArkTSUtils.locks.AsyncLock, action: () => void | Promise<void>): Promise<void> {
  // HarmonyOS修复：正确处理同步和异步操作
  // lockAsync期望回调返回Promise<void>，我们需要确保action执行完成后再释放锁
  await lock.lockAsync(async () => {
    const result = action();
    // 如果action返回Promise，等待其完成；如果是同步操作，直接执行
    if (result instanceof Promise) {
      await result;
    }
    // 回调返回void，符合lockAsync的期望
  });
}