/*
 * @Copyright (c) Huawei Technologies Co., Ltd. 2025-2025. All rights reserved.
 */

package webrtc_cj

import std.collection.concurrent.ConcurrentHashMap
import std.sync.*
import std.ast.Expr

@C
struct FFICreateVideoSourceParameters{
    public var width: Float64
    public var height: Float64
    public var facingMode: CString
    public var isScreencast: Bool
    public init(width: Float64, height: Float64, facingMode: CString, isScreencast: Bool) {
        this.width = width
        this.height = height
        this.facingMode = facingMode
        this.isScreencast = isScreencast
    }
}

sealed abstract class WebrtcClass {
    protected var ID: Int64 // ptr
    protected let randomid = WebRtcGlobal.getCurrentId()

    protected init() {
        this.ID = -1
    }

    protected init(id: Int64, that: WebrtcClass) {
        this.ID = id
        WebRtcGlobal.map.add(this.randomid, that)
        WebRtcGlobal.OBJECT_POOL.add(id, that)
    }

    protected init(that: WebrtcClass) {
        this.ID = -1
    }

    public func getID(): Int64{
        return ID
    }

    public func isNone(): Bool {
        return this.ID == -1
    }

    protected func checkThis():Unit {
        if (isNone()) {
            throw NoneValueException("The C++class corresponding to class is empty")
        }
    }
}

public class AudioDeviceModule <: WebrtcClass {
    public init(admOption: admOptions) {
        super(unsafe {ffi_newAudioDeviceModule(CJ_AudioDeviceModuleOptions(
            inputOptionsSource: ffiSourceType.GET(admOption.input.Source),
            inputOptionsSampleRate: admOption.input.SampleRate,
            inputOptionsUseLowLatency: admOption.input.UseLowLatency,
            outputOptionsUsage: ffiStreamUsage.GET(admOption.output.Usage),
            outputOptionsSampleRate: admOption.output.SampleRate,
            outputOptionsUseLowLatency: admOption.output.UseLowLatency,
            useStereoInput: admOption.useStereoInput,
            useStereoOutput: admOption.useStereoOutput,
            audioSampleFormat: ffiAudioSampleFormat.GET(admOption.audioSampleFormat)
        ))}, this)
    }
}

public class PeerConnectionFactory <: WebrtcClass {
    public init(adm: AudioDeviceModule, videoMode: VideoEncoderAndDecoderMode) {
        super(unsafe {
            if (VideoEncoderAndDecoderMode.GET(videoMode)) {
                ffi_newHardwarePeerConnectionFactory(adm.ID, ffi_newHardwareVideoEncoderFactory(), ffi_newHardwareVideoDecoderFactory())
            } else {
                ffi_newSoftwarePeerConnectionFactory(adm.ID, ffi_newSoftwareVideoEncoderFactory(), ffi_newSoftwareVideoDecoderFactory())
            }
        }, this)
    }

    public func createPeerConnection(config: RTCConfiguration): RTCPeerConnection {
        unsafe {
            RTCPeerConnection(ffiPeerConnectionFactory_ffiCreatePeerConnection(this.ID, config.cpp))
        }
    }

    public func SetDefault(): Unit{
        unsafe {
            ffi_SetDefault(this.ID)
        }
    }

    public func startAecDump(fd: Int32, max_size_bytes: Int32): Bool {
        return unsafe {ffi_StartAecDump(this.getID(), fd, max_size_bytes)}
    }

    public func stopAecDump(): Unit{
        unsafe {
            ffi_StopAecDump(this.getID())
        }
    }

    public func createAudioSource(audioOptions: CJ_MediaTrackConstraintSet): AudioSource {
        return AudioSource(this, audioOptions)
    }
    public func createAudioTrack(id: String, source: AudioSource): AudioTrack {
        return AudioTrack(this, id, source)
    }
    public func createVideoSource(ffiCVSP: CJ_MediaTrackConstraintSet, isScreen: Bool): VideoSource {
        return VideoSource(this, ffiCVSP, isScreen)
    }
    public func createVideoTrack(id: String, source: VideoSource): VideoTrack {
        return VideoTrack(this, id, source)
    }


}

public class AudioSource <: WebrtcClass {
    init(pcf: PeerConnectionFactory, audioOptions: CJ_MediaTrackConstraintSet) {
        super(unsafe {ffi_createAudioSource(pcf.ID, CJ_TO_CPP_DisplayMediaStreamOptions(copyMediaTrackConstraintSet(audioOptions)))}, this)
    }
}

public class VideoTrack <: MediaStreamTrack {
    public init(pcf: PeerConnectionFactory, tag: String, ffiVideoSource: VideoSource) {
        super( unsafe {ffi_createVideoTrack(pcf.ID, LibC.mallocCString(tag), ffiVideoSource.ID)}, this)
    }

    public init(ffiMST: CJ_MediaStreamTrack) {
        super(ffiMST)
    }

    public init(id: Int64) {
        super(id, this)
    }
    ~init(){
        DelObject(this.ID)
    }
}

public class AudioTrack <: MediaStreamTrack {
    public init(pcf: PeerConnectionFactory, tag: String, source: AudioSource) {
        super(unsafe {ffi_createAudioTrack(pcf.ID, LibC.mallocCString(tag), source.ID)}, this)
    }

}

public class VideoSource <: WebrtcClass {
    init(pcf: PeerConnectionFactory, ffiCVSP: CJ_MediaTrackConstraintSet, isScreen: Bool) {
        super(unsafe{ffi_createVideoSource(pcf.ID, CJ_TO_CPP_DisplayMediaStreamOptions(copyMediaTrackConstraintSet(ffiCVSP)), isScreen)}, this)
    }
}

public open class MediaStreamTrack <: WebrtcClass {
    public var kind: String = ""
    public var id: String = ""
    public var enabled: Bool = false
    public var readyState: String = ""

    protected init(id: Int64, t:MediaStreamTrack) {
        super(id, t)
        this.kind = unsafe {ffiMediaStreamTrack_getKind(id).toString()}
        this.id = unsafe {ffiMediaStreamTrack_getId(id).toString()}
        this.readyState = unsafe {ffiMediaStreamTrack_getReadyState(id).toString()}
        this.enabled = unsafe {ffiMediaStreamTrack_getEnabled(id)}
    }

    protected init(ffiMST: CJ_MediaStreamTrack) {
        this.kind = ffiMST.kind.toString()
        this.ID = ffiMST.ptr_id
        this.enabled = ffiMST.enabled
        this.readyState = ffiMST.readyState.toString()
        this.id = ffiMST.id.toString()
    }

    public func GetSource(): Int64 {
        unsafe {
            return ffi_webrtc_ffiMediaStreamTrack_GetSource(this.ID)
        }
    }

    public func ToJson(): CJ_ffiMediaStreamTrackJson {
        unsafe {
            return ffi_webrtc_ffiMediaStreamTrack_ToJson(this.ID)
        }
    }
}

public class RtpReceiver <: WebrtcClass {
    public init(id: Int64) {
        super(id, this)
    }
    ~init(){
        DelObject(this.ID)
    }
}

public class RtpTransceiver <: WebrtcClass {
    public init(id: Int64) {
        super(id, this)
    }
    ~init(){
        DelObject(this.ID)
    }
}

public class MediaStream <: WebrtcClass {
    public init(id: Int64) {
        super(id, this)
    }

    public init() {
        super(this)
    }
    ~init(){
        DelObject(this.ID)
    }

    public func getTracks(): Array<MediaStreamTrack> {
        checkThis()
        unsafe {
            let ret : CJ_ReturnArray = ffi_webrtc_FFIMediaStream_GetTracks(this.ID)
            let arr = Array<MediaStreamTrack>(ret.size, repeat: unsafe {zeroValue<MediaStreamTrack>()})
            for (i in 0..ret.size) {
                arr[i] = VideoTrack(ret.ptr.read(i))
            }
            return arr
        }
    }

    public func getAudioTracks(): Array<MediaStreamTrack> {
        checkThis()
        unsafe {
            let ret:CJ_ReturnArray = ffi_webrtc_FFIMediaStream_GetAudioTracks(this.ID)
            let arr = Array<MediaStreamTrack>(ret.size, repeat: unsafe {zeroValue<MediaStreamTrack>()})
            for (i in 0..ret.size) {
                arr[i] = VideoTrack(ret.ptr.read(i))
            }
            return arr
        }
    }

    public func getVideoTracks(): Array<MediaStreamTrack> {
        unsafe {
            let ret:CJ_ReturnArray = ffi_webrtc_FFIMediaStream_GetVideoTracks(this.ID)
            let arr = Array<MediaStreamTrack>(ret.size, repeat: unsafe {zeroValue<MediaStreamTrack>()})
            for (i in 0..ret.size) {
                arr[i] = VideoTrack(ret.ptr.read(i))
            }
            return arr
        }
    }
}


public class MediaDevices <: WebrtcClass {
    var call: Option<(mediaStream: MediaStream) -> Unit> = None
    public init() {
        super(unsafe {ffi_webrtc_mediaDevices_create()}, this)
    }

    public func getDisplayMedia(video: CJ_MediaTrackConstraintSet,
                                audio: Bool,
                                systemAudio: Bool): MediaStream
    {
        var captureVideo: CJ_TO_CPP_DisplayMediaStreamOptions = CJ_TO_CPP_DisplayMediaStreamOptions(copyMediaTrackConstraintSet(video))
        var captureAudio: CJ_TO_CPP_DisplayMediaStreamOptions = CJ_TO_CPP_DisplayMediaStreamOptions(audio)
        var captureohosSystemAudio: CJ_TO_CPP_DisplayMediaStreamOptions = CJ_TO_CPP_DisplayMediaStreamOptions(systemAudio)

        unsafe {
             return MediaStream(ffi_webrtc_mediaDevices_getDisplayMedia(this.ID, captureVideo, captureAudio, captureohosSystemAudio))
        }
    }
}

foreign {
    func ffiPeerConnectionFactory_ffiCreatePeerConnection(cpp_ptr: Int64, config: CJ_RTCConfiguration): Int64
    func ffi_newNativeVideoRenderer(surfaceId: CString): Int64
    func ffi_setVideoTrack(ffiNVR: Int64, surfaceId: Int64): Unit
    func ffi_setMirror(ffiNVR: Int64, mirrorBool: Bool): Unit
    func ffi_setMirrorVertically(ffiNVR: Int64, mirrorVerticallyBool: Bool): Unit
    func ffi_setScalingMode(ffiNVR: Int64 , scalingMode: Int32): Unit
    func ffi_release(ffiNVR: Int64): Unit

    func ffi_newAudioDeviceModule(admOptions: CJ_AudioDeviceModuleOptions): Int64
    func ffi_newHardwareVideoEncoderFactory(): Int64
    func ffi_newHardwareVideoDecoderFactory(): Int64
    func ffi_newSoftwareVideoEncoderFactory(): Int64
    func ffi_newSoftwareVideoDecoderFactory(): Int64

    // func ffi_newPeerConnectionFactory(ffiADM_int64: Int64, ffiHVEF_int64: Int64 , ffiHVDF_int64: Int64): Int64

    func ffi_newHardwarePeerConnectionFactory(ffiADM_int64: Int64, ffiHVEF_int64: Int64 , ffiHVDF_int64: Int64): Int64
    func ffi_newSoftwarePeerConnectionFactory(ffiADM_int64: Int64, ffiSVEF_int64: Int64 , ffiSVDF_int64: Int64): Int64

    func ffi_createAudioSource(ffiPCF_int64: Int64, ffiao: CJ_TO_CPP_DisplayMediaStreamOptions): Int64
    func ffi_createAudioTrack(ffiPCF_int64: Int64, ffi_audioId: CString, ffiAudioSourceId: Int64): Int64
    func ffi_createVideoSource(ffiPCF_int64: Int64, ffiCVSP: CJ_TO_CPP_DisplayMediaStreamOptions, isScreen: Bool): Int64
    func ffi_createVideoTrack(ffiPCF_int64: Int64, ffi_videoId: CString, ffiVideoSourceId: Int64): Int64
    func ffi_SetDefault(ffiPCF_int64: Int64): Unit
    func ffi_StartAecDump(ffiPCF_int64: Int64, fd: Int32, max_size_bytes: Int32): Bool
    func ffi_StopAecDump(ffiPCF_int64: Int64): Unit

    func ffi_SetSurfaceId(surfaceId: Int64): Unit
    func ffi_ChangeSurface(surfaceId: Int64, width: Float64, height: Float64): Unit
    func ffi_DrawPattern(surfaceId: Int64):Unit
    func ffi_ChangeColor(surfaceId: Int64): Unit
    func ffi_DestroySurface(surfaceId: Int64): Unit
    func ffi_GetXComponentHasDraw(surfaceId: Int64): Bool;
    func ffi_XComponentHasChangeColor(surfaceId: Int64): Bool;

    // webrtc::MediaDevices
    func ffi_webrtc_mediaDevices_create(): Int64
    func ffi_webrtc_mediaDevices_getDisplayMedia(mediaDevicesPtr: Int64, video: CJ_TO_CPP_DisplayMediaStreamOptions,
                                                        audio:CJ_TO_CPP_DisplayMediaStreamOptions,
                                                        systemAudio:CJ_TO_CPP_DisplayMediaStreamOptions): Int64

    func ffi_webrtc_mediaDevices_getUserMedia(mediaDevicesPtr: Int64, video: CJ_TO_CPP_DisplayMediaStreamOptions,
                                                        audio:CJ_TO_CPP_DisplayMediaStreamOptions): Int64  // TODO
    func ffi_webrtc_mediaDevices_enumerateDevices(mediaDevicesPtr: Int64): CJ_ReturnEnumerateDevicesInfo
    func ffi_webrtc_mediaDevices_getSupportedConstraints(mediaDevicesPtr: Int64): Int64

    // webrtc::FFIMediaStream
    func ffi_webrtc_FFIMediaStream_AddTrack(FFIMediaStreamPtr: Int64,mst: Int64): Unit
    func ffi_webrtc_FFIMediaStream_RemoveTrack(FFIMediaStreamPtr: Int64,mst: Int64): Unit
    func ffi_webrtc_FFIMediaStream_GetTrackById(FFIMediaStreamPtr: Int64,trackId: CString): Int64
    func ffi_webrtc_FFIMediaStream_GetTracks(FFIMediaStreamPtr: Int64): CJ_ReturnArray
    func ffi_webrtc_FFIMediaStream_GetAudioTracks(FFIMediaStreamPtr: Int64): CJ_ReturnArray
    func ffi_webrtc_FFIMediaStream_GetVideoTracks(FFIMediaStreamPtr: Int64): CJ_ReturnArray
    // webrtc::ffiMediaStreamTrack
    func ffi_webrtc_ffiMediaStreamTrack_GetSource(ffiMediaStreamTrackPtr: Int64): Int64
    func ffi_webrtc_ffiMediaStreamTrack_ToJson(ffiMediaStreamTrackPtr: Int64): CJ_ffiMediaStreamTrackJson

    func peerConnection_addTrack(cpp_ptr: Int64, ffiMST_ptr: Int64, streamVec: CJ_ArrayMediaStream): Int64
    func peerConnection_setLocalDescription(cpp_ptr: Int64, description: CJ_RTCSessionDescription, pe: CFunc<(Int64, CJ_ErrorMessage) -> Unit>): Unit
    func peerConnection_setRemoteDescription(cpp_ptr: Int64, description: CJ_RTCSessionDescription, pe: CFunc<(Int64, CJ_ErrorMessage) -> Unit>): Unit
    func peerConnection_createOffer(cpp_ptr: Int64, iceRestart: Bool): CJ_FFICreateSdpObserver_result
    func peerConnection_createAnswer(cpp_ptr: Int64): CJ_FFICreateSdpObserver_result
    func peerConnection_addIceCandidate(cpp_ptr: Int64, candidate: CJ_RTCIceCandidateInit): Unit
    func peerConnection_createDataChannel(cpp_ptr: Int64, label: CString, dataChannelDict: CJ_RTCDataChannelInit): Int64
    func peerConnection_getSenders(cpp_ptr: Int64): CPointer<Int64>
    func peerConnection_getTransceivers(cpp_ptr: Int64): CPointer<Int64>
    func peerConnection_restartIce(cpp_ptr: Int64): Unit
    func peerConnection_setConfiguration(cpp_ptr: Int64, configuration: CJ_RTCConfiguration): Unit
    func peerConnection_close(cpp_ptr: Int64): Unit
    func peerConnection_setAudioRecording(cpp_ptr: Int64, recording: Bool): Unit
    func peerConnection_setAudioPlayout(cpp_ptr: Int64, playout: Bool): Unit
    func peerConnection_SetCallBackCreateOffer_(cpp_ptr: Int64, pe: CFunc<(Int64, Bool, CJ_RTCSessionDescription, CString) -> Unit>): Unit
    func peerConnection_SetCallBackCreateAnswer_(cpp_ptr: Int64, pe: CFunc<(Int64, Bool, CJ_RTCSessionDescription, CString) -> Unit>): Unit
    func peerConnection_SetAddIceCandidate_(cpp_ptr: Int64, pe: CFunc<(Int64, CString) -> Unit>): Unit
    func peerConnection_getReceivers(cpp_ptr: Int64): CPointer<Int64>

    func ffiMediaStreamTrack_getKind(cpp_ptr: Int64): CString
    func ffiMediaStreamTrack_getEnabled(cpp_ptr: Int64): Bool
    func ffiMediaStreamTrack_getReadyState(cpp_ptr: Int64): CString
    func ffiMediaStreamTrack_getId(cpp_ptr: Int64): CString
    func ffiMediaStreamTrack_Stop(cpp_ptr: Int64):Unit

    func ffiDtmfSender_set_class_key(cpp_ptr: Int64, classKey: Int64): Unit
    func ffiDtmfSender_GetCanInsertDTMF(cpp_ptr: Int64): Bool
    func ffiDtmfSender_GetToneBuffer(cpp_ptr: Int64): CString
    func ffiDtmfSender_InsertDTMF(cpp_ptr: Int64, tones: CString, duration: Int64, interToneGap: Int64): Bool
    func ffiDtmfSender_set_OnToneChange(cpp_ptr: Int64, pe: CFunc<(Int64, CString) -> Unit>): Unit

    func ffi_EnableLogThreads(): Unit
    func ffi_EnableLogTimeStamps(): Unit
    func ffi_EnableLogToDebugOutput(LoggingSeverity: Int32): Unit
}

public func EnableLogThreads(): Unit {
    unsafe {
        ffi_EnableLogThreads()
    }
}

public func EnableLogTimeStamps(): Unit {
    unsafe {
        ffi_EnableLogTimeStamps()
    }
}

public func EnableLogToDebugOutput(logging: LoggingSeverity): Unit {
    unsafe {
        ffi_EnableLogToDebugOutput(LoggingSeverity.GET(logging))
    }
}

public func copyMediaTrackConstraintSet(constraintSet: CJ_MediaTrackConstraintSet): CJToCpp_MediaTrackConstraintSet {
    var copy: CJToCpp_MediaTrackConstraintSet = CJToCpp_MediaTrackConstraintSet(width: constraintSet.width, 
    height: constraintSet.height,
    aspectRatio: constraintSet.aspectRatio,
    frameRate: constraintSet.frameRate,
    facingMode: constraintSet.facingMode.toString(),
    resizeMode: constraintSet.resizeMode,
    sampleRate: constraintSet.sampleRate,
    sampleSize: constraintSet.sampleSize,
    echoCancellation: constraintSet.echoCancellation,
    autoGainControl: constraintSet.autoGainControl,
    noiseSuppression: constraintSet.noiseSuppression,
    latency: constraintSet.latency,
    channelCount: constraintSet.channelCount,
    deviceId: constraintSet.deviceId,
    groupId: constraintSet.groupId,
    ohosScreenCaptureMode: constraintSet.ohosScreenCaptureMode.toString(),
    ohosScreenCaptureDisplayId: constraintSet.ohosScreenCaptureDisplayId,
    ohosScreenCaptureMissionId: constraintSet.ohosScreenCaptureMissionId,
    ohosScreenCaptureWindowFilter: constraintSet.ohosScreenCaptureWindowFilter,
    ohosScreenCaptureAudioFilter: constraintSet.ohosScreenCaptureAudioFilter,
    ohosScreenCaptureSkipPrivacyMode: constraintSet.ohosScreenCaptureSkipPrivacyMode,
    ohosScreenCaptureAutoRotation: constraintSet.ohosScreenCaptureAutoRotation)
    return copy
}
