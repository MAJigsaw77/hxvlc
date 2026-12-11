package hxvlc.openfl.html5;

#if (openfl && html5)
import haxe.Int64;
import haxe.io.Bytes;
import haxe.io.Path;

import hxvlc.openfl.Location;
import hxvlc.openfl.Texture;
import hxvlc.openfl.Video;

import js.Browser;
import js.html.VideoElement;
import js.html.XMLHttpRequest;

import openfl.Lib;
import openfl.display.BitmapData;
import openfl.utils.Assets;

using StringTools;

@:access(openfl.display.BitmapData)
@:access(openfl.display3D.textures.TextureBase)
class HTML5Video
{
	@:noCompletion
	private var video:Video;

	@:noCompletion
	private var source:Null<String>;

	@:noCompletion
	private var videoElement:VideoElement;

	@:noCompletion
	private var ownedObjectUrl:Null<String>;

	@:noCompletion
	private var endEventSent:Bool = false;

	@:noCompletion
	private var stoppedEventSent:Bool = true;

	@:noCompletion
	private var errorEventSent:Bool = false;

	@:noCompletion
	private var lastReportedLength:Int64 = Int64.ofInt(-2);

	@:noCompletion
	private var stoppedByUser:Bool = false;

	@:noCompletion
	private var framePending:Bool = false;

	@:noCompletion
	private var inputRepeat:Int = 0;

	@:noCompletion
	private var inputRepeatRemaining:Int = 0;

	@:noCompletion
	private var startTime:Float = 0;

	@:noCompletion
	private var stopTime:Float = -1;

	@:noCompletion
	private var stopTimeReached:Bool = false;

	public function new(video:Video, ?instance:Dynamic):Void
	{
		this.video = video;

		videoElement = cast Browser.document.createElement('video');

		videoElement.controls = false;

		videoElement.autoplay = false;

		videoElement.preload = 'auto';

		videoElement.muted = false;

		untyped videoElement.playsInline = true;

		untyped videoElement.disablePictureInPicture = true;

		videoElement.addEventListener('loadedmetadata', onLoadedMetadata);
		videoElement.addEventListener('loadeddata', onLoadedData);
		videoElement.addEventListener('playing', onPlayingEvent);
		videoElement.addEventListener('pause', onPausedEvent);
		videoElement.addEventListener('ended', onEndedEvent);
		videoElement.addEventListener('error', onErrorEvent);
		videoElement.addEventListener('timeupdate', onTimeUpdateEvent);
		videoElement.addEventListener('durationchange', onDurationChangeEvent);
		videoElement.addEventListener('seeked', onSeekedEvent);
		videoElement.addEventListener('resize', onVideoResize);
	}

	public function load(location:Location, ?options:Array<String>):Bool
	{
		if (videoElement == null)
			return false;

		if (location != null && !(location is Bytes) && (location is String))
		{
			final location:String = cast(location, String);

			if (!isDirectSource(location))
			{
				if (sourceExists(location))
					return loadInternal(location, options);
				else if (Assets.exists(location))
				{
					final assetPath:Null<String> = Assets.getPath(location);

					if (assetPath != null)
					{
						if (sourceExists(assetPath))
							return loadInternal(assetPath, options);
						else
						{
							try
							{
								final assetBytes:Bytes = Assets.getBytes(location);

								if (assetBytes != null)
									return loadBytes(assetBytes, mimeType(Path.extension(location)), options);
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
		return load(location, options);
	}

	public function loadFromSubItem(index:Int, ?options:Array<String>):Bool
	{
		return false;
	}

	public function parseWithOptions(parse_flag:Int, timeout:Int):Bool
	{
		return false;
	}

	public function parseStop():Void {}

	public function addSlave(type:Int, location:String, select:Bool):Bool
	{
		return false;
	}

	public function getVideoDescription():Array<Dynamic>
	{
		return [];
	}

	public function getAudioDescription():Array<Dynamic>
	{
		return [];
	}

	public function getSpuDescription():Array<Dynamic>
	{
		return [];
	}

	public function play():Bool
	{
		if (videoElement == null || source == null)
			return false;

		if (stoppedEventSent || videoElement.ended)
			inputRepeatRemaining = inputRepeat;

		stoppedByUser = false;
		endEventSent = false;
		errorEventSent = false;

		requestPlayback();

		return true;
	}

	@:noCompletion
	private function requestPlayback():Void
	{
		final promise:Dynamic = js.Syntax.code('{0}.play()', videoElement);

		if (promise != null)
		{
			js.Syntax.code('{0}.then(null, {1})', promise, function(error:Dynamic):Void
			{
				if (videoElement != null)
				{
					dispatchError('HTMLVideoElement.play() failed: ${Std.string(error)}');
				}
			});
		}
	}

	public function stop():Void
	{
		if (videoElement == null || source == null)
			return;

		stoppedByUser = true;

		videoElement.pause();

		if (videoElement.readyState >= 1)
		{
			videoElement.currentTime = 0;
		}

		dispatchStopped();
	}

	public function pause():Void
	{
		if (videoElement != null && source != null)
		{
			videoElement.pause();
		}
	}

	public function resume():Void
	{
		play();
	}

	public function togglePaused():Void
	{
		if (source == null || videoElement == null)
			return;

		if (videoElement.paused)
		{
			resume();
		}
		else
		{
			pause();
		}
	}

	public function getMeta(e_meta:Int):Null<String>
	{
		return null;
	}

	public function setMeta(e_meta:Int, value:String):Void {}

	public function saveMeta():Bool
	{
		return false;
	}

	public function dispose():Void
	{
		if (videoElement == null)
			return;

		videoElement.removeEventListener('loadedmetadata', onLoadedMetadata);
		videoElement.removeEventListener('loadeddata', onLoadedData);
		videoElement.removeEventListener('playing', onPlayingEvent);
		videoElement.removeEventListener('pause', onPausedEvent);
		videoElement.removeEventListener('ended', onEndedEvent);
		videoElement.removeEventListener('error', onErrorEvent);
		videoElement.removeEventListener('timeupdate', onTimeUpdateEvent);
		videoElement.removeEventListener('durationchange', onDurationChangeEvent);
		videoElement.removeEventListener('seeked', onSeekedEvent);
		videoElement.removeEventListener('resize', onVideoResize);

		releaseSource();

		@:nullSafety(Off)
		videoElement = null;
	}

	public function getMrl():Null<String>
	{
		return source;
	}

	public function getStats():Null<Dynamic>
	{
		return null;
	}

	public function getDuration():Int64
	{
		if (videoElement == null)
			return -1;

		final seconds:Float = videoElement.duration;

		return Math.isFinite(seconds) && seconds >= 0 ? Int64.fromFloat(seconds * 1000000) : -1;
	}

	public function getIsPlaying():Bool
	{
		return videoElement != null && source != null && !videoElement.paused && !videoElement.ended;
	}

	public function getLength():Int64
	{
		if (videoElement == null)
			return -1;

		final seconds:Float = videoElement.duration;

		return Math.isFinite(seconds) && seconds >= 0 ? Int64.fromFloat(seconds * 1000) : -1;
	}

	public function getTime():Int64
	{
		return videoElement == null ? 0 : Int64.fromFloat(videoElement.currentTime * 1000);
	}

	public function setTime(value:Int64):Int64
	{
		if (videoElement != null && videoElement.readyState >= 1)
		{
			videoElement.currentTime = Math.max(0, int64ToFloat(value) / 1000);
		}

		return value;
	}

	public function getPosition():Float
	{
		if (videoElement == null)
			return 0;

		final total:Float = int64ToFloat(getLength());

		return total <= 0 ? 0 : int64ToFloat(getTime()) / total;
	}

	public function setPosition(value:Float):Float
	{
		final bounded:Float = Math.isFinite(value) ? Math.max(0, Math.min(1, value)) : getPosition();

		final total:Float = int64ToFloat(getLength());

		if (total > 0)
		{
			setTime(Int64.fromFloat(total * bounded));
		}

		return value;
	}

	public function getRate():Float
	{
		return videoElement == null ? 1 : videoElement.playbackRate;
	}

	public function setRate(value:Float):Float
	{
		if (videoElement != null && Math.isFinite(value) && value > 0)
		{
			videoElement.playbackRate = value;
		}

		return value;
	}

	public function getVolume():Float
	{
		return videoElement == null ? 1 : videoElement.volume;
	}

	public function setVolume(value:Float):Float
	{
		if (videoElement != null && Math.isFinite(value))
		{
			videoElement.volume = Math.max(0, Math.min(1, value));
		}

		return value;
	}

	public function getIsSeekable():Bool
	{
		return videoElement != null && videoElement.seekable != null && videoElement.seekable.length > 0;
	}

	public function getVideoTrackCount():Int
	{
		return -1;
	}

	public function getVideoTrack():Int
	{
		return -1;
	}

	public function setVideoTrack(value:Int):Int
	{
		return value;
	}

	public function getAudioTrackCount():Int
	{
		return -1;
	}

	public function getAudioTrack():Int
	{
		return -1;
	}

	public function setAudioTrack(value:Int):Int
	{
		return value;
	}

	public function getSpuTrackCount():Int
	{
		return -1;
	}

	public function getSpuTrack():Int
	{
		return -1;
	}

	public function setSpuTrack(value:Int):Int
	{
		return value;
	}

	@:noCompletion
	public function update():Void
	{
		if (videoElement == null || errorEventSent || videoElement.readyState < 2)
			return;

		if (!framePending && videoElement.paused)
			return;

		framePending = false;

		renderCurrentFrame();
	}

	@:noCompletion
	private function parseOptions(options:Array<String>):Void
	{
		inputRepeat = 0;
		inputRepeatRemaining = 0;
		videoElement.loop = false;
		startTime = 0;
		stopTime = -1;
		stopTimeReached = false;
		videoElement.muted = false;

		if (options == null)
			return;

		for (rawOption in options)
		{
			if (rawOption == null)
				continue;

			var option:String = rawOption.trim();

			if (option.length == 0)
				continue;

			if (option.startsWith(':'))
				option = option.substr(1);

			if (option.startsWith('--'))
				option = option.substr(2);

			final separator:Int = option.indexOf('=');
			final name:String = (separator >= 0 ? option.substring(0, separator) : option).toLowerCase();
			final value:Null<String> = separator >= 0 ? option.substring(separator + 1) : null;

			switch (name)
			{
				case 'input-repeat':
					final repeat:Null<Int> = value != null ? Std.parseInt(value) : null;

					if (repeat != null)
					{
						inputRepeat = repeat < 0 ? 0 : repeat;
						videoElement.loop = inputRepeat == 65535; //shortuint16 
					}

				case 'start-time':
					final time:Float = value != null ? Std.parseFloat(value) : Math.NaN;

					if (Math.isFinite(time) && time >= 0)
						startTime = time;

				case 'stop-time':
					final time:Float = value != null ? Std.parseFloat(value) : Math.NaN;

					if (Math.isFinite(time) && time > 0)
						stopTime = time;

				case 'rate':
					final rate:Float = value != null ? Std.parseFloat(value) : Math.NaN;

					if (Math.isFinite(rate) && rate > 0)
						videoElement.playbackRate = rate;

				case 'no-audio' | 'mute':
					videoElement.muted = value == null || value != '0' && value != 'false';

				case 'audio' | 'no-mute':
					videoElement.muted = value == null ? false : value == '0' || value == 'false';

				default:
			}
		}

		inputRepeatRemaining = videoElement.loop ? 0 : inputRepeat;
	}

	@:noCompletion
	private function loadInternal(location:Location, ?options:Array<String>):Bool
	{
		if (location != null)
		{
			if ((location is String))
			{
				final path:String = cast(location, String);

				if (path.length > 0)
					return startSource(path, false, options);
			}
			else if ((location is Bytes))
				return loadBytes(cast(location, Bytes), 'video/mp4', options);
		}

		return false;
	}

	@:noCompletion
	private function loadBytes(bytes:Bytes, type:String, ?options:Array<String>):Bool
	{
		if (bytes == null || bytes.length == 0)
			return false;

		final blob:Dynamic = js.Syntax.code('new Blob([{0}], { type: {1} })', bytes.getData(), type);

		final url:String = js.Syntax.code('URL.createObjectURL({0})', blob);

		return startSource(url, true, options);
	}

	@:noCompletion
	private function startSource(value:String, ownsUrl:Bool, ?options:Array<String>):Bool
	{
		releaseSource();

		parseOptions(options == null ? [] : options);

		source = value;
		ownedObjectUrl = ownsUrl ? value : null;
		endEventSent = false;
		stoppedEventSent = true;
		errorEventSent = false;
		stoppedByUser = false;
		lastReportedLength = Int64.ofInt(-2);
		framePending = false;

		video.onOpening.dispatch();

		if (value.startsWith('http://') || value.startsWith('https://'))
		{
			videoElement.crossOrigin = 'anonymous';
		}
		else
		{
			videoElement.removeAttribute('crossorigin');
		}

		videoElement.src = value;

		videoElement.load();

		return true;
	}

	@:noCompletion
	private function releaseSource():Void
	{
		stoppedByUser = true;

		videoElement.pause();

		videoElement.removeAttribute('src');

		videoElement.load();

		if (ownedObjectUrl != null)
		{
			js.Syntax.code('URL.revokeObjectURL({0})', ownedObjectUrl);
			ownedObjectUrl = null;
		}

		source = null;
		framePending = false;
	}

	@:noCompletion
	private function setupFrameBuffer(width:Int, height:Int):Void
	{
		if (videoElement == null || width <= 0 || height <= 0)
			return;

		if (Lib.current.stage?.context3D == null)
			return;

		if (video.bitmapData != null && video.bitmapData.width == width && video.bitmapData.height == height)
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
	private function renderCurrentFrame():Void
	{
		if (videoElement == null || videoElement.readyState < 2 || videoElement.videoWidth <= 0 || videoElement.videoHeight <= 0)
			return;

		if (video.bitmapData == null
			|| video.bitmapData.width != videoElement.videoWidth
			|| video.bitmapData.height != videoElement.videoHeight)
			setupFrameBuffer(videoElement.videoWidth, videoElement.videoHeight);

		if (video.bitmapData == null || video.bitmapData.__texture == null)
			return;

		final videoTexture:Texture = cast(video.bitmapData.__texture, Texture);

		videoTexture.uploadFromVideoElement(videoElement);

		video.invalidateRender();
	}

	@:noCompletion
	private function onLoadedMetadata(_):Void
	{
		if (videoElement == null || source == null)
			return;

		if (videoElement.videoWidth <= 0 || videoElement.videoHeight <= 0)
		{
			dispatchError('The loaded media does not contain a video track.');
			return;
		}

		setupFrameBuffer(videoElement.videoWidth, videoElement.videoHeight);

		if (startTime > 0)
			videoElement.currentTime = startTime;

		updateDuration();
	}

	@:noCompletion
	private function onLoadedData(_):Void
	{
		if (videoElement == null || source == null)
			return;

		setupFrameBuffer(videoElement.videoWidth, videoElement.videoHeight);

		framePending = true;
	}

	@:noCompletion
	private function onSeekedEvent(_):Void
	{
		framePending = true;
	}

	@:noCompletion
	private function onVideoResize(_):Void
	{
		if (videoElement != null && source != null)
		{
			setupFrameBuffer(videoElement.videoWidth, videoElement.videoHeight);

			framePending = true;
		}
	}

	@:noCompletion
	private function onPlayingEvent(_):Void
	{
		if (videoElement == null)
			return;

		stoppedByUser = false;
		stopTimeReached = false;
		endEventSent = false;
		stoppedEventSent = false;
		video.onPlaying.dispatch();
	}

	@:noCompletion
	private function onPausedEvent(_):Void
	{
		if (videoElement == null || videoElement.ended || stoppedByUser || stopTimeReached || videoElement.readyState == 0)
			return;

		video.onPaused.dispatch();
	}

	@:noCompletion
	private function onEndedEvent(_):Void
	{
		if (videoElement == null)
			return;

		if (!endEventSent)
		{
			endEventSent = true;

			video.onEndReached.dispatch();
		}

		if (!stoppedByUser && inputRepeatRemaining != 0)
		{
			if (inputRepeatRemaining > 0)
				inputRepeatRemaining--;

			videoElement.currentTime = startTime;
			requestPlayback();
			return;
		}

		dispatchStopped();
	}

	@:noCompletion
	private function onErrorEvent(_):Void
	{
		if (videoElement == null)
			return;

		final error:Dynamic = videoElement.error;

		final message:String = error == null ? 'The browser could not load or decode the video.' : 'HTMLMediaError(${js.Syntax.code('{0}.code', error)}): ${js.Syntax.code('{0}.message || "Unknown media error"', error)}';

		dispatchError(message);
	}

	@:noCompletion
	private function onTimeUpdateEvent(_):Void
	{
		if (videoElement == null)
			return;

		video.onTimeChanged.dispatch(getTime());

		video.onPositionChanged.dispatch(getPosition());

		if (stopTime > 0 && !stopTimeReached && videoElement.currentTime >= stopTime)
		{
			stopTimeReached = true;
			videoElement.pause();
			onEndedEvent(null);
		}
	}

	@:noCompletion
	private function onDurationChangeEvent(_):Void
	{
		if (videoElement != null)
		{
			updateDuration();
		}
	}

	@:noCompletion
	private function updateDuration():Void
	{
		final currentLength:Int64 = getLength();

		if (currentLength != lastReportedLength)
		{
			lastReportedLength = currentLength;

			video.onLengthChanged.dispatch(currentLength);
		}
	}

	@:noCompletion
	private function dispatchError(message:String):Void
	{
		if (errorEventSent || videoElement == null)
			return;

		errorEventSent = true;

		video.onEncounteredError.dispatch(message);
	}

	@:noCompletion
	private function dispatchStopped():Void
	{
		if (stoppedEventSent)
			return;

		stoppedEventSent = true;

		video.onStopped.dispatch();
	}

	@:noCompletion
	private static function int64ToFloat(value:Dynamic):Float
	{
		return js.Syntax.typeof(value) == 'number' ? value : Std.parseFloat(Int64.toStr(value));
	}

	@:noCompletion
	private static function sourceExists(url:String):Bool
	{
		if (url == null || url.length == 0)
			return false;

		try
		{
			final xhr:XMLHttpRequest = new XMLHttpRequest();

			xhr.open('HEAD', url, false);

			xhr.send();

			if (xhr.status == 405 || xhr.status == 501)
				return true;

			final contentType:String = xhr.getResponseHeader('Content-Type') ?? '';

			if (xhr.status >= 200 && xhr.status < 400 && !contentType.startsWith('text/html'))
				return true;
		}
		catch (e:Dynamic) {}

		return false;
	}

	@:noCompletion
	private function isDirectSource(path:String):Bool
	{
		return path.startsWith('http://') || path.startsWith('https://') || path.startsWith('blob:') || path.startsWith('data:') || path.startsWith('file://');
	}

	@:noCompletion
	private function mimeType(extension:String):String
	{
		return switch (extension.toLowerCase())
		{
			case '3gp': 'video/3gpp';
			case 'mkv': 'video/x-matroska';
			case 'mov': 'video/quicktime';
			case 'ogv' | 'ogg': 'video/ogg';
			case 'webm': 'video/webm';
			default: 'video/mp4';
		};
	}
}
#end
