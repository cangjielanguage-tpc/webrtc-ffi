#include "ffi_media_stream_track.h"
#include "ffi_exception.h"
#include "ffi_media_source.h"
#include <cstdint>




namespace webrtc {

ffiMediaStreamTrack::ffiMediaStreamTrack(
    std::shared_ptr<PeerConnectionFactoryWrapper> factory,
    rtc::scoped_refptr<MediaStreamTrackInterface> track)
{
    factory_ = factory;
    track_ = track;
    track_->RegisterObserver(this);
}

ffiMediaStreamTrack::~ffiMediaStreamTrack()
{
    track_->UnregisterObserver(this);
    RemoveAllVideoSinks();
    if (IsAudioTrack()){
        factory_->RemoveAudioSource(track_);
    } else if (IsVideoTrack()) {
        factory_->RemoveVideoSource(track_);
    }
}

void ffiMediaStreamTrack::AddSink(rtc::VideoSinkInterface<VideoFrame>* sink)
{
    this->AddVideoSink(sink);
}

void ffiMediaStreamTrack::RemoveSink(rtc::VideoSinkInterface<VideoFrame>* sink)
{
    this->RemoveVideoSink(sink);
}

void ffiMediaStreamTrack::RemoveVideoSink(rtc::VideoSinkInterface<VideoFrame>* sink)
{
    {
        std::lock_guard<std::mutex> lock(sinksMutex_);
        if (videoSinks_.erase(sink) == 0) {
            return;
        }
    }

    auto videoTrack = static_cast<VideoTrackInterface*>(track_.get());
    videoTrack->RemoveSink(sink);
}

void ffiMediaStreamTrack::AddVideoSink(rtc::VideoSinkInterface<VideoFrame>* sink)
{
    {
        std::lock_guard<std::mutex> lock(sinksMutex_);
        auto setRet = videoSinks_.insert(sink);
        if (!setRet.second) {
            return;
        }
    }

    auto videoTrack = static_cast<VideoTrackInterface*>(track_.get());
    videoTrack->AddOrUpdateSink(sink, rtc::VideoSinkWants());
}

char* ffiMediaStreamTrack::GetKind()
{
    RTC_DLOG(LS_VERBOSE) << __FUNCTION__;

    if (!track_) {
        CANGJIE_THROW("Illegal state");
    }

    auto retKind = track_->kind();

    auto kind = new char[retKind.size() + 1];
    webrtc_scp(kind, retKind.size() + 1, retKind.c_str(), retKind.size());

    return kind;
}

char* ffiMediaStreamTrack::GetId()
{
    RTC_DLOG(LS_VERBOSE) << __FUNCTION__;

    if (!track_) {
        CANGJIE_THROW("Illegal state");
    }

    auto retId = track_->id();

    auto id = new char[retId.size() + 1];
    webrtc_scp(id, retId.size() + 1, retId.c_str(), retId.size());

    return id;
}

bool ffiMediaStreamTrack::GetEnabled()
{
    RTC_DLOG(LS_VERBOSE) << __FUNCTION__;

    if (!track_) {
        CANGJIE_THROW("Illegal state");
    }

    return track_->enabled();
}

char* ffiMediaStreamTrack::GetReadyState()
{
    RTC_DLOG(LS_VERBOSE) << __FUNCTION__;

    if (!track_) {
        CANGJIE_THROW("Illegal state");
    }

    const std::string mediaStreamTrackStateLive = "live";
    const std::string mediaStreamTrackStateEnded = "ended";

    auto state = track_->state();
    switch (state) {
        case MediaStreamTrackInterface::kLive: {
            auto readyState = new char[mediaStreamTrackStateLive.size() + 1];
            webrtc_scp(readyState,
                mediaStreamTrackStateLive.size() + 1,
                mediaStreamTrackStateLive.c_str(),
                mediaStreamTrackStateLive.size());
            return readyState;
        }
        case MediaStreamTrackInterface::kEnded: {
            auto readyState = new char[mediaStreamTrackStateEnded.size() + 1];
            webrtc_scp(readyState,
                mediaStreamTrackStateEnded.size() + 1,
                mediaStreamTrackStateEnded.c_str(),
                mediaStreamTrackStateEnded.size());
            return readyState;
        }
        default: {
            break;
        }
    }

    CANGJIE_THROW("Illegal state");
}

void ffiMediaStreamTrack::Stop()
{
    RTC_DLOG(LS_VERBOSE) << __FUNCTION__;

    if (!track_) {
        CANGJIE_THROW("Illegal state");
    }

    auto state = track_->state();
    if (state == MediaStreamTrackInterface::kEnded) {
        RTC_LOG(LS_VERBOSE) << "The track is already ended";
        return;
    }

    RemoveAllVideoSinks();

    return;
}

bool ffiMediaStreamTrack::IsVideoTrack() const
{
    return (track_->kind() == MediaStreamTrackInterface::kVideoKind);
}

bool ffiMediaStreamTrack::IsAudioTrack() const
{
    return (track_->kind() == MediaStreamTrackInterface::kAudioKind);
}


void ffiMediaStreamTrack::RemoveAllVideoSinks()
{
    RTC_DLOG(LS_VERBOSE) << __FUNCTION__;

    if (!IsVideoTrack()) {
        return;
    }

    std::set<rtc::VideoSinkInterface<VideoFrame>*> sinks;
    {
        UNUSED std::lock_guard<std::mutex> lock(sinksMutex_);
        videoSinks_.swap(sinks);
    }

    auto videoTrack = static_cast<VideoTrackInterface*>(track_.get());
    for (auto& sink : sinks) {
        if (sink) {
            videoTrack->RemoveSink(sink);
        }
    }
}

void ffiMediaStreamTrack::OnChanged()
{
    RTC_DLOG(LS_INFO) << __FUNCTION__ << "(" << track_->kind() << ") state=" << track_->state()
                      << ", enabled=" << track_->enabled();
}


CJ_ffiMediaStreamTrackJson ffiMediaStreamTrack::ToJson()
{
    CJ_ffiMediaStreamTrackJson js;
    if (track_) {
        js.id = track_->id().c_str();
        js.kind = track_->kind().c_str();
        js.enabled = track_->enabled() != 0;
        auto state = track_->state();
        switch (state) {
            case MediaStreamTrackInterface::kLive:
                js.readyState = "live";
                break;
            case MediaStreamTrackInterface::kEnded:
                js.readyState = "ended";
                break;
            default:
                break;
        }
        return js;
    }
    CANGJIE_THROW("Track_ is empty in the toJson function");
    return js;
}


int64_t ffiMediaStreamTrack::GetSource()
{
    if (!track_) {
        CANGJIE_THROW("Illegal state");
    }
    
    if (IsAudioTrack()) {
        auto audioSource = factory_->GetAudioSource(track_);
        if (audioSource) {
            return (int64_t)FFIAudioSource::NewInstance(audioSource);
        }
    } else if (IsVideoTrack()) {
        auto videoSource = factory_->GetVideoSource(track_);
        if (videoSource) {
            return (int64_t)FFIVideoSource::NewInstance(videoSource);
        }
    }

    return -1;
}

} // namespace webrtc
