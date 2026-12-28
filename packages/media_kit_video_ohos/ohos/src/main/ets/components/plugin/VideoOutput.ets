// SPDX-License-Identifier: MIT
// Copyright (c) 2023 Huawei Device Co., Ltd. All rights reserved.


import hilog from '@ohos.hilog';
import { TextureRegistry, SurfaceTextureEntry } from '@ohos/flutter_ohos';
import { TextureUpdateCallback } from './TextureUpdateCallback';
import { ArkTSUtils } from '@kit.ArkTS';

/**
 * VideoOutput类管理视频输出表面和纹理注册
 */
export default class VideoOutput {
  private static readonly TAG: string = 'VideoOutput';
  private id: number = 0;
  private wid: number = 0;
  private surfaceTextureEntry: SurfaceTextureEntry | null = null;
  private textureUpdateCallback: TextureUpdateCallback;
  private textureRegistry: TextureRegistry;
  private width:number=1
  private height:number=1
  // private lock: Object = new Object();
  private lock = new ArkTSUtils.locks.AsyncLock();

  /**
   * 构造函数
   * @param textureRegistry 纹理注册表引用
   * @param textureUpdateCallback 纹理更新回调
   */
  constructor(textureRegistry: TextureRegistry, textureUpdateCallback: TextureUpdateCallback) {
    this.textureRegistry = textureRegistry;
    this.textureUpdateCallback = textureUpdateCallback;
    this.registerSurfaceProducer();
  }

  /**
   * 注册表面生产者
   */
  private registerSurfaceProducer(): void {
    synchronized(this.lock, () => {
      try {
        // 注册纹理并获取SurfaceTextureEntry
        this.surfaceTextureEntry = this.textureRegistry.registerTexture(this.textureRegistry.getTextureId());
        if (this.surfaceTextureEntry) {
          this.id = this.surfaceTextureEntry.getTextureId();
          // 在鸿蒙平台，我们使用surfaceId作为wid
          this.wid = this.surfaceTextureEntry.getSurfaceId();

          // HarmonyOS修复：延迟通知纹理更新，避免初始化时闪烁
          // 在API 22及以上，需要更长的延迟确保texture完全初始化
          setTimeout(() => {
            try {
              if (this.surfaceTextureEntry && this.id > 0) {
                // 延迟通知纹理更新，确保texture完全准备好
                // 使用更长的延迟（50ms），确保texture在Flutter端完全注册后再通知
                this.textureUpdateCallback.onTextureUpdate(
                  this.id,
                  this.wid,
                  this.width, // 初始宽度
                  this.height  // 初始高度
                );
              }
            } catch (error) {
              hilog.error(0x0000, VideoOutput.TAG, 'onTextureUpdate error: %{public}s', (error as Error).toString());
            }
          }, 50); // 延迟50ms，确保texture完全初始化

          hilog.info(0x0000, VideoOutput.TAG, 'Surface registered successfully: id=%{public}d, wid=%{public}d', this.id, this.wid);
        }
      } catch (error) {
        hilog.error(0x0000, VideoOutput.TAG, 'registerSurfaceProducer error: %{public}s', (error as Error).toString());
      }
    });
  }

  /**
   * 设置表面大小
   * @param width 宽度
   * @param height 高度
   */
  public setSurfaceSize(width: number, height: number): void {
    synchronized(this.lock, () => {
      try {
        if (this.surfaceTextureEntry) {
          // HarmonyOS修复：避免在API 22及以上出现texture闪烁
          // 检查尺寸是否真的改变，避免不必要的更新
          const sizeChanged = this.width !== width || this.height !== height;

          if (sizeChanged) {
            // 先更新内部尺寸记录
            this.width = width;
            this.height = height;

            // HarmonyOS修复：完全移除notifyTextureResizing调用
            // 在API 22及以上，notifyTextureResizing会导致texture闪烁
            // Flutter的Texture widget会根据rect自动调整大小，不需要手动通知
            // 只通知Flutter端更新尺寸信息即可

            // 延迟通知纹理更新，确保texture完全准备好
            // 使用requestAnimationFrame类似的机制，在下一帧更新
            setTimeout(() => {
              try {
                if (this.surfaceTextureEntry && this.id > 0) {
                  // 只通知Flutter端更新尺寸，不调用notifyTextureResizing
                  // Flutter端会根据rect自动调整Texture widget的大小
                  this.textureUpdateCallback.onTextureUpdate(
                    this.id,
                    this.wid,
                    width,
                    height
                  );
                }
              } catch (error) {
                hilog.error(0x0000, VideoOutput.TAG, 'onTextureUpdate error: %{public}s', (error as Error).toString());
              }
            }, 33); // 延迟两帧（约33ms），确保texture完全稳定后再更新

            hilog.info(0x0000, VideoOutput.TAG, 'Surface size set: %{public}d x %{public}d', width, height);
          }
        }
      } catch (error) {
        hilog.error(0x0000, VideoOutput.TAG, 'setSurfaceSize error: %{public}s', (error as Error).toString());
      }
    });
  }

  /**
   * 释放资源
   */
  public dispose(): void {
    synchronized(this.lock, () => {
      try {
        if (this.surfaceTextureEntry) {
          // 通知纹理清理
          this.textureUpdateCallback.onTextureUpdate(
            this.id,
            0, // 清除wid
            0,
            0
          );

          // 释放表面纹理条目
          this.surfaceTextureEntry.release();
          this.surfaceTextureEntry = null;

          hilog.info(0x0000, VideoOutput.TAG, 'Surface disposed successfully: id=%{public}d', this.id);
        }
      } catch (error) {
        hilog.error(0x0000, VideoOutput.TAG, 'dispose error: %{public}s', (error as Error).toString());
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
async function synchronized<T>(lock: ArkTSUtils.locks.AsyncLock, action: () => T | Promise<T>): Promise<void> {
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


