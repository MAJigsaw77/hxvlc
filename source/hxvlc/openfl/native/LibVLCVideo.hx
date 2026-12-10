package hxvlc.openfl.native;

#if (openfl && cpp)
import haxe.Int64;
import haxe.io.Bytes;
import haxe.io.BytesData;
import haxe.io.Path;

import hxvlc.impl.Instance;
import hxvlc.impl.Media;
import hxvlc.impl.MediaPlayer;
import hxvlc.impl.Stats;
import hxvlc.impl.TrackDescription;
import hxvlc.impl.events.MediaEvents;
import hxvlc.impl.events.MediaPlayerEvents;
import hxvlc.impl.output.AudioOutput;
import hxvlc.impl.output.VideoOutput;
import hxvlc.openfl.Location;
import hxvlc.openfl.Texture;
import hxvlc.openfl.Video;
import hxvlc.util.Handle;
import hxvlc.util.MainLoop;

import lime.utils.UInt8Array;

import openfl.Lib;
import openfl.display.BitmapData;
import openfl.utils.Assets;

import sys.FileSystem;

using StringTools;

#if lime_openal
import cpp.Stdlib;

import lime.media.openal.AL;
import lime.media.openal.ALBuffer;
import lime.media.openal.ALSource;
#elseif lime_miniaudio
import cpp.Pointer;
import cpp.RawPointer;

import lime.media.AudioBuffer;
import lime.media.AudioSource;
import lime.media.miniaudio.MAAudioRingBuffer;
import lime.media.miniaudio.MAAudioRingBufferConfig;
#end

#if lime_miniaudio
@:access(lime.media.AudioBuffer)
#end
@:access(openfl.display3D.textures.TextureBase)
@:access(openfl.display.BitmapData)
class LibVLCVideo
{
	@:noCompletion
	private var video:Video;

	@:noCompletion
	private var instance:Null<Instance>;

	@:noCompletion
	private var mediaPlayer:MediaPlayer;

	@:noCompletion
	private var mediaPlayerEvents:MediaPlayerEvents;

	@:noCompletion
	private var mediaEvents:Null<MediaEvents>;

	@:noCompletion
	private var videoOutput:Null<VideoOutput>;

	@:noCompletion
	private var audioOutput:Null<AudioOutput>;

	#if lime_openal
	#if lime_funkin
	@:noCompletion
	private var alUseSOFT_direct_channels:Null<Bool>;
	#end

	@:noCompletion
	private var alSource:Null<ALSource>;

	@:noCompletion
	private var alBufferPool:Null<Array<ALBuffer>>;

	@:noCompletion
	private var alQueuedBuffers:Null<Array<ALBuffer>>;

	@:noCompletion
	private var alSampleRate:Null<Int>;

	@:noCompletion
	private var alFormat:Null<Int>;

	@:noCompletion
	private var alFrameSize:Null<Int>;
	#elseif lime_miniaudio
	@:noCompletion
	private var audioSource:Null<AudioSource>;

	@:noCompletion
	private var audioSourceInitialGain:Float = 1;
	#end

	@:nullSafety(Off)
	public function new(video:Video, ?instance:Instance):Void
	{
		this.video = video;

		if (instance == null)
		{
			while (Handle.loading)
				Sys.sleep(0.05);

			Handle.init();

			instance = Handle.sharedInstance;
		}

		this.instance = instance;

		this.mediaPlayer = new MediaPlayer(instance);

		this.mediaPlayerEvents = new MediaPlayerEvents(mediaPlayer);

		// I know this looks silly but, for some reason trying to null the instance inside one of the callbacks (for example onEndReached)
		// crashes the whole thing, so by dispatching the events inside the main thread we bypass this issue, obviously this isnt the best solution
		// but it is what it is
		this.mediaPlayerEvents.onOpening = () -> MainLoop.runInMainThread(() -> video.onOpening.dispatch());
		this.mediaPlayerEvents.onPlaying = () -> MainLoop.runInMainThread(() -> video.onPlaying.dispatch());
		this.mediaPlayerEvents.onStopped = () -> MainLoop.runInMainThread(() -> video.onStopped.dispatch());
		this.mediaPlayerEvents.onPaused = () -> MainLoop.runInMainThread(() -> video.onPaused.dispatch());
		this.mediaPlayerEvents.onEndReached = () -> MainLoop.runInMainThread(() -> video.onEndReached.dispatch());
		this.mediaPlayerEvents.onEncounteredError = () -> MainLoop.runInMainThread(() -> video.onEncounteredError.dispatch('Unknown Error'));
		this.mediaPlayerEvents.onCorked = () -> MainLoop.runInMainThread(() -> video.onCorked.dispatch());
		this.mediaPlayerEvents.onUncorked = () -> MainLoop.runInMainThread(() -> video.onUncorked.dispatch());
		this.mediaPlayerEvents.onESAdded = (type:Int, id:Int) -> MainLoop.runInMainThread(() -> video.onESAdded.dispatch(type, id));
		this.mediaPlayerEvents.onESDeleted = (type:Int, id:Int) -> MainLoop.runInMainThread(() -> video.onESDeleted.dispatch(type, id));
		this.mediaPlayerEvents.onESSelected = (type:Int, id:Int) -> MainLoop.runInMainThread(() -> video.onESSelected.dispatch(type, id));
		this.mediaPlayerEvents.onTimeChanged = (time:Int64) -> MainLoop.runInMainThread(() -> video.onTimeChanged.dispatch(time));
		this.mediaPlayerEvents.onPositionChanged = (position:Single) -> MainLoop.runInMainThread(() -> video.onPositionChanged.dispatch(position));
		this.mediaPlayerEvents.onLengthChanged = (length:Int64) -> MainLoop.runInMainThread(() -> video.onLengthChanged.dispatch(length));
		this.mediaPlayerEvents.onMediaChanged = (media:Media) -> MainLoop.runInMainThread(() -> video.onMediaChanged.dispatch(media));

		setupVideo();

		setupAudio();
	}

	public function load(location:Location, ?options:Array<String>):Bool
	{
		if (location != null && !(location is Bytes) && (location is String))
		{
			final location:String = cast(location, String);

			if (!location.contains('://'))
			{
				final absolutePath:String = FileSystem.absolutePath(location);

				if (FileSystem.exists(absolutePath))
					return loadInternal(absolutePath, options);
				else if (Assets.exists(location))
				{
					final assetPath:Null<String> = Assets.getPath(location);

					if (assetPath != null)
					{
						if (FileSystem.exists(assetPath) && Path.isAbsolute(assetPath))
							return loadInternal(assetPath, options);
						else if (FileSystem.exists(assetPath) && !Path.isAbsolute(assetPath))
							return loadInternal(FileSystem.absolutePath(assetPath), options);
						else if (!Path.isAbsolute(assetPath))
						{
							try
							{
								final assetBytes:Bytes = Assets.getBytes(location);

								if (assetBytes != null)
									return loadInternal(assetBytes, options);
							}
							catch (e:Dynamic)
								return false;
						}
					}

					return false;
				}
				else
				{
					return false;
				}
			}
		}

		return loadInternal(location, options);
	}

	public function precache(location:Location, ?options:Array<String>):Bool
	{
		if (load(location, options) && play())
		{
			pause();

			return true;
		}

		return false;
	}

	public function loadFromSubItem(index:Int, ?options:Array<String>):Bool
	{
		return setMediaToMediaPlayer(mediaPlayer.media?.subitems()[index], options);
	}

	public function parseWithOptions(parse_flag:Int, timeout:Int):Bool
	{
		return mediaPlayer.media?.parseWithOptions(parse_flag, timeout) ?? false;
	}

	public function parseStop():Void
	{
		mediaPlayer.media?.parseStop();
	}

	public function addSlave(type:Int, location:String, select:Bool):Bool
	{
		function convertAbsToURL(path:String):String
		{
			#if windows
			return 'file:///${Path.normalize(FileSystem.absolutePath(path))}';
			#else
			return 'file://${Path.normalize(FileSystem.absolutePath(path))}';
			#end
		}

		if (!location.contains('://'))
		{
			final absolutePath:String = FileSystem.absolutePath(location);

			if (FileSystem.exists(absolutePath))
				return mediaPlayer.addSlave(type, convertAbsToURL(location), select);
			else if (Assets.exists(location))
			{
				final assetPath:Null<String> = Assets.getPath(location);

				if (assetPath != null)
				{
					if (FileSystem.exists(assetPath) && Path.isAbsolute(assetPath))
						return mediaPlayer.addSlave(type, convertAbsToURL(assetPath), select);
					else if (FileSystem.exists(assetPath) && !Path.isAbsolute(assetPath))
						return mediaPlayer.addSlave(type, FileSystem.absolutePath(assetPath), select);
				}

				return false;
			}
		}

		return mediaPlayer.addSlave(type, location, select);
	}

	public function getVideoDescription():Array<TrackDescription>
	{
		return mediaPlayer.getVideoDescription();
	}

	public function getAudioDescription():Array<TrackDescription>
	{
		return mediaPlayer.getAudioDescription();
	}

	public function getSpuDescription():Array<TrackDescription>
	{
		return mediaPlayer.getSpuDescription();
	}

	public function play():Bool
	{
		return mediaPlayer.play();
	}

	public function stop():Void
	{
		mediaPlayer.stop();
	}

	public function pause():Void
	{
		mediaPlayer.pause();
	}

	public function resume():Void
	{
		mediaPlayer.resume();
	}

	public function togglePaused():Void
	{
		mediaPlayer.togglePaused();
	}

	public function getMeta(e_meta:Int):Null<String>
	{
		return mediaPlayer.media?.getMeta(e_meta);
	}

	public function setMeta(e_meta:Int, value:String):Void
	{
		mediaPlayer.media?.setMeta(e_meta, value);
	}

	public function saveMeta():Bool
	{
		return mediaPlayer.media?.saveMeta() ?? false;
	}

	public function dispose():Void
	{
		mediaPlayer.destroy();

		#if lime_openal
		if (alSource != null)
		{
			if (AL.getSourcei(alSource, AL.SOURCE_STATE) != AL.STOPPED)
				AL.sourceStop(alSource);

			if (alBufferPool != null)
			{
				for (alBuffer in AL.sourceUnqueueBuffers(alSource, AL.getSourcei(alSource, AL.BUFFERS_QUEUED)))
					alBufferPool.push(alBuffer);
			}

			AL.deleteSource(alSource);

			alSource = null;
		}

		if (alBufferPool != null)
		{
			AL.deleteBuffers(alBufferPool);
			alBufferPool = null;
		}

		alQueuedBuffers = null;
		#elseif lime_miniaudio
		@:nullSafety(Off)
		if (audioSource != null)
		{
			audioSource.dispose();

			if (audioSource.buffer != null)
			{
				audioSource.buffer.dispose();
				audioSource.buffer = null;
			}

			audioSource = null;
		}
		#end
	}

	public function getMrl():Null<String>
	{
		return mediaPlayer.media?.mrl;
	}

	public function getStats():Null<Stats>
	{
		return mediaPlayer.media?.stats;
	}

	public function getDuration():Int64
	{
		return mediaPlayer.media?.duration ?? -1;
	}

	public function getIsPlaying():Bool
	{
		return mediaPlayer.isPlaying;
	}

	public function getLength():Int64
	{
		return mediaPlayer.length;
	}

	public function getTime():Int64
	{
		return mediaPlayer.time;
	}

	public function setTime(value:Int64):Int64
	{
		videoOutput?.invalidate();

		return mediaPlayer.time = value;
	}

	public function getPosition():Single
	{
		return mediaPlayer.position;
	}

	public function setPosition(value:Single):Single
	{
		videoOutput?.invalidate();

		return mediaPlayer.position = value;
	}

	public function getRate():Single
	{
		return mediaPlayer.rate;
	}

	public function setRate(value:Single):Single
	{
		return mediaPlayer.rate = value;
	}

	public function getVolume():Float
	{
		#if lime_openal
		return alSource != null ? AL.getSourcef(alSource, AL.GAIN) : 1;
		#elseif lime_miniaudio
		return audioSource != null ? audioSource.gain : audioSourceInitialGain;
		#else
		return 1;
		#end
	}

	public function setVolume(value:Float):Float
	{
		#if lime_openal
		if (alSource != null)
		{
			AL.sourcef(alSource, AL.GAIN, value);
		}
		#elseif lime_miniaudio
		if (audioSource != null)
		{
			audioSource.gain = value;
		}
		else
		{
			audioSourceInitialGain = value;
		}
		#end

		return value;
	}

	public function getIsSeekable():Bool
	{
		return mediaPlayer.isSeekable;
	}

	public function getVideoTrackCount():Int
	{
		return mediaPlayer.videoTrackCount;
	}

	public function getVideoTrack():Int
	{
		return mediaPlayer.videoTrack;
	}

	public function setVideoTrack(value:Int):Int
	{
		return mediaPlayer.videoTrack = value;
	}

	public function getAudioTrackCount():Int
	{
		return mediaPlayer.audioTrackCount;
	}

	public function getAudioTrack():Int
	{
		return mediaPlayer.audioTrack;
	}

	public function setAudioTrack(value:Int):Int
	{
		return mediaPlayer.audioTrack = value;
	}

	public function getSpuTrackCount():Int
	{
		return mediaPlayer.spuTrackCount;
	}

	public function getSpuTrack():Int
	{
		return mediaPlayer.spuTrack;
	}

	public function setSpuTrack(value:Int):Int
	{
		return mediaPlayer.spuTrack = value;
	}

	@:access(hxvlc.impl.output.VideoOutput)
	@:noCompletion
	public function update():Void
	{
		if (videoOutput != null && videoOutput.framePending.exchange(false))
		{
			videoOutput.mutex.acquire();

			if (video.bitmapData != null && video.bitmapData.__texture != null && videoOutput.pixels != null)
			{
				final videoTexture:Texture = cast(video.bitmapData.__texture, Texture);

				videoTexture.uploadFromTypedArray(UInt8Array.fromBytes(Bytes.ofData(videoOutput.pixels)));

				video.invalidateRender();
			}

			videoOutput.mutex.release();
		}
	}

	@:noCompletion
	private function loadInternal(location:Location, ?options:Array<String>):Bool
	{
		var media:Null<Media> = null;

		if (location != null)
		{
			@:nullSafety(Off)
			{
				if ((location is String))
				{
					if (location.contains('://'))
						media = Media.fromLocation(instance, location);
					else
						media = Media.fromPath(instance, location);
				}
				else if ((location is Bytes))
					media = Media.fromBytes(instance, cast(location, Bytes));
			}
		}

		return setMediaToMediaPlayer(media, options);
	}

	@:noCompletion
	private function setMediaToMediaPlayer(media:Null<Media>, ?options:Array<String>):Bool
	{
		if (media != null)
		{
			if (options != null && options.length > 0)
			{
				for (option in options)
					media.addOption(option);
			}

			// I know this looks silly but, for some reason trying to null the instance inside one of the callbacks (for example onEndReached)
			// crashes the whole thing, so by dispatching the events inside the main thread we bypass this issue, obviously this isnt the best solution
			// but it is what it is
			mediaEvents = new MediaEvents(media);
			mediaEvents.onMetaChanged = (type:Int) -> MainLoop.runInMainThread(() -> video.onMediaMetaChanged.dispatch(type));
			mediaEvents.onParsedChanged = (status:Int) -> MainLoop.runInMainThread(() -> video.onMediaParsedChanged.dispatch(status));
			mediaEvents.onSubItemAdded = (child:Media) -> MainLoop.runInMainThread(() -> video.onMediaSubItemAdded.dispatch(child));
			mediaEvents.onDurationChanged = (duration:Int64) -> MainLoop.runInMainThread(() -> video.onMediaDurationChanged.dispatch(duration));
			mediaEvents.onSubItemTreeAdded = (item:Media) -> MainLoop.runInMainThread(() -> video.onMediaSubItemTreeAdded.dispatch(item));

			mediaPlayer.media = media;

			media.destroy();

			return true;
		}

		return false;
	}

	@:noCompletion
	private function setupVideo():Void
	{
		// The rendering is forced to be runned in the mainthread because of issues within openfl and flixel,
		// so rather than having a crash, it would be best to keep it using this,
		// it isnt the end of the world tho since, even with async rendering, the performance woudnt change,
		// we aint losing nothing ¯\(ツ)/¯
		videoOutput = new VideoOutput(mediaPlayer, null, null, "RV32", 4);
		videoOutput.onFormatSetup = (width:Int, height:Int) -> MainLoop.runInMainThread(() -> videoOutput_onSetup(width, height));
	}

	@:noCompletion
	private function videoOutput_onSetup(width:Int, height:Int):Void
	{
		if (videoOutput == null || Lib.current.stage?.context3D == null)
			return;

		if (video.bitmapData != null && (video.bitmapData.width == width && video.bitmapData.height == height))
			return;

		if (video.bitmapData != null)
			video.bitmapData.dispose();

		video.bitmapData = new BitmapData(0, 0, true, 0);

		video.bitmapData.rect.setTo(0, 0, width, height);

		video.bitmapData.__texture = new Texture(Lib.current.stage.context3D, width, height);
		video.bitmapData.__textureContext = video.bitmapData.__texture.__textureContext;
		video.bitmapData.__resize(width, height);
		video.bitmapData.__isValid = true;

		video.onVideoFormatSetup.dispatch();
	}

	@:noCompletion
	private function setupAudio():Void
	{
		#if lime_openal
		#if lime_funkin
		alUseSOFT_direct_channels ??= AL.isExtensionPresent("AL_SOFT_direct_channels")
			&& AL.isExtensionPresent("AL_SOFT_direct_channels_remix");
		#end
		alSource ??= AL.createSource();
		alBufferPool ??= AL.genBuffers(64);
		alQueuedBuffers ??= [];

		#if lime_funkin
		if (alUseSOFT_direct_channels == true)
		{
			AL.sourcei(alSource, AL.DIRECT_CHANNELS_SOFT, AL.REMIX_UNMATCHED_SOFT);
		}
		#end
		#end

		audioOutput = new AudioOutput(mediaPlayer);
		audioOutput.onMapFormat = audioOutput_onMapFormat;
		audioOutput.onMapChannels = audioOutput_onMapChannels;
		audioOutput.onMapRate = audioOutput_onMapRate;
		audioOutput.onFormatSetup = audioOutput_onFormatSetup;
		audioOutput.onPlay = audioOutput_onPlay;
		audioOutput.onPause = audioOutput_onPause;
		audioOutput.onResume = audioOutput_onResume;
		audioOutput.onFlush = audioOutput_onFlush;
	}

	@:noCompletion
	private function audioOutput_onMapFormat(format:String):String
	{
		#if (lime_openal || lime_miniaudio)
		return 'S16N';
		#else
		return format;
		#end
	}

	@:noCompletion
	private function audioOutput_onMapChannels(channels:Int):Int
	{
		#if lime_openal
		return channels == 1 ? 1 : 2;
		#else
		return channels;
		#end
	}

	@:noCompletion
	private function audioOutput_onMapRate(rate:Int):Int
	{
		return rate;
	}

	@:noCompletion
	private function audioOutput_onFormatSetup(format:String, rate:Int, channels:Int):Bool
	{
		#if lime_openal
		alSampleRate = rate;

		switch (channels)
		{
			case 1:
				alFormat = AL.getEnumValue('AL_FORMAT_MONO16');
			case 2:
				alFormat = AL.getEnumValue('AL_FORMAT_STEREO16');
		}

		alFrameSize = Stdlib.sizeof(cpp.Int16) * channels;

		return true;
		#elseif lime_miniaudio
		@:nullSafety(Off)
		if (audioSource != null)
		{
			audioSource.dispose();

			if (audioSource.buffer != null)
			{
				audioSource.buffer.dispose();
				audioSource.buffer = null;
			}

			audioSource = null;
		}

		final ringBufferConfig:MAAudioRingBufferConfig = MAAudioRingBufferConfig.init(S16, channels, rate, rate * 2);

		final ringBuffer:MAAudioRingBuffer = MAAudioRingBuffer.init(ringBufferConfig);

		if (ringBuffer != null)
		{
			audioSource = new AudioSource();

			audioSource.buffer = createAudioBuffer(ringBuffer, ringBufferConfig);

			audioSource.init();

			audioSource.gain = audioSourceInitialGain;

			video.onAudioFormatSetup.dispatch();

			return true;
		}

		return false;
		#else
		return false;
		#end
	}

	#if lime_miniaudio
	@:noCompletion
	private function createAudioBuffer(ringBuffer:MAAudioRingBuffer, ringBufferConfig:MAAudioRingBufferConfig):AudioBuffer
	{
		final audioBuffer:AudioBuffer = new AudioBuffer();

		audioBuffer.frames = ringBuffer.get_length_in_pcm_frames();

		audioBuffer.sampleRate = ringBufferConfig.sampleRate;
		audioBuffer.channels = ringBufferConfig.channels;
		audioBuffer.format = ringBufferConfig.format;

		audioBuffer.__srcMAAudioRingBuffer = ringBuffer;

		return audioBuffer;
	}
	#end

	@:noCompletion
	private function audioOutput_onPlay(samples:BytesData):Void
	{
		#if lime_openal
		if (alSource != null && alBufferPool != null && alQueuedBuffers != null && alFormat != null && alFrameSize != null && alSampleRate != null)
		{
			final processed:Int = AL.getSourcei(alSource, AL.BUFFERS_PROCESSED);

			if (processed > 0)
			{
				final alUnqueuedBuffers:Array<ALBuffer> = AL.sourceUnqueueBuffers(alSource, processed);

				for (alBuffer in alUnqueuedBuffers)
				{
					alBufferPool.push(alBuffer);
				}

				alQueuedBuffers.splice(0, processed);
			}

			var alBuffer:Null<ALBuffer> = alBufferPool.shift();

			alBuffer ??= AL.createBuffer();

			if (alBuffer != null)
			{
				AL.bufferData(alBuffer, alFormat, UInt8Array.fromBytes(Bytes.ofData(samples)), samples.length * alFrameSize, alSampleRate);

				AL.sourceQueueBuffer(alSource, alBuffer);

				alQueuedBuffers.push(alBuffer);

				if (AL.getSourcei(alSource, AL.SOURCE_STATE) != AL.PLAYING)
					AL.sourcePlay(alSource);
			}
		}
		#elseif lime_miniaudio
		if (audioSource != null && audioSource.buffer?.__srcMAAudioRingBuffer != null)
		{
			audioSource.buffer.__srcMAAudioRingBuffer.write_pcm_frames(Pointer.ofArray(samples), samples.length);

			if (audioSource != null && !audioSource.playing)
			{
				audioSource.play();
			}
		}
		#end
	}

	@:noCompletion
	private function audioOutput_onPause():Void
	{
		#if lime_openal
		if (alSource != null && AL.getSourcei(alSource, AL.SOURCE_STATE) != AL.PAUSED)
		{
			AL.sourcePause(alSource);
		}
		#elseif lime_miniaudio
		if (audioSource != null && audioSource.playing)
		{
			audioSource.pause();
		}
		#end
	}

	@:noCompletion
	private function audioOutput_onResume():Void
	{
		#if lime_openal
		if (alSource != null && AL.getSourcei(alSource, AL.SOURCE_STATE) == AL.PAUSED)
		{
			AL.sourcePlay(alSource);
		}
		#elseif lime_miniaudio
		if (audioSource != null && !audioSource.playing)
		{
			audioSource.play();
		}
		#end
	}

	@:noCompletion
	private function audioOutput_onFlush():Void
	{
		#if lime_openal
		if (alSource != null && AL.getSourcei(alSource, AL.SOURCE_STATE) != AL.STOPPED)
		{
			AL.sourceStop(alSource);
		}
		#elseif lime_miniaudio
		if (audioSource != null)
		{
			if (audioSource.playing)
			{
				audioSource.pause();
			}

			if (audioSource.buffer?.__srcMAAudioRingBuffer != null)
			{
				// When we are changing the time of the LibVLC media player this function is called,
				// if we dont drain the audio frames currently present,
				// the audio will start to become glitchy.
				final frameCount:Int = audioSource.buffer.__srcMAAudioRingBuffer.get_length_in_pcm_frames();

				if (frameCount > 0)
				{
					final mappedBuffer:RawPointer<cpp.Void> = untyped NULL;

					final mappedFrameCount:Int = audioSource.buffer.__srcMAAudioRingBuffer.map_consume(frameCount,
						Pointer.fromRaw(RawPointer.addressOf(mappedBuffer)));

					if (mappedFrameCount > 0)
						audioSource.buffer.__srcMAAudioRingBuffer.unmap_consume(mappedFrameCount);
				}
			}
		}
		#end
	}
}
#end
