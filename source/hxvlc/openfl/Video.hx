package hxvlc.openfl;

#if (openfl && (cpp || html5))
import haxe.Int64;

import lime.app.Event;

import openfl.display.Bitmap;
import openfl.display.BitmapData;

#if cpp
import hxvlc.impl.Instance;
import hxvlc.impl.Media;
import hxvlc.impl.Stats;
import hxvlc.impl.TrackDescription;
import hxvlc.openfl.native.LibVLCVideo;
#else
import hxvlc.openfl.html5.HTML5Video;
#end

/** This class is a video player that uses LibVLC on native and VideoElement on html5 for seamless integration with OpenFL display objects. */
class Video extends Bitmap
{
	/** The media resource locator (MRL). */
	public var mrl(get, never):Null<String>;

	/** Duration of the media in microseconds. */
	public var duration(get, never):Int64;

	/** Statistics related to the media (not supported on html5, always `null`). */
	#if cpp
	public var stats(get, never):Null<Stats>;
	#else
	public var stats(get, never):Null<Dynamic>;
	#end

	/** Indicates whether the media is currently playing. */
	public var isPlaying(get, never):Bool;

	/** Length of the media in milliseconds. */
	public var length(get, never):Int64;

	/** Current time position in the media in milliseconds. */
	public var time(get, set):Int64;

	/** Current playback position as a percentage (0.0 to 1.0). */
	#if cpp
	public var position(get, set):Single;
	#else
	public var position(get, set):Float;
	#end

	/** Playback rate of the video. */
	#if cpp
	public var rate(get, set):Single;
	#else
	public var rate(get, set):Float;
	#end

	/** Volume level (0.0 to 1.0). */
	public var volume(get, set):Float;

	/** Indicates whether seeking is supported. */
	public var isSeekable(get, never):Bool;

	/** Total number of available video tracks (not supported on html5, always `-1`). */
	public var videoTrackCount(get, never):Int;

	/** Selected video track (not supported on html5, always `-1`). */
	public var videoTrack(get, set):Int;

	/** Total number of available audio tracks (not supported on html5, always `-1`). */
	public var audioTrackCount(get, never):Int;

	/** Selected audio track (not supported on html5, always `-1`). */
	public var audioTrack(get, set):Int;

	/** Total number of available subtitle tracks (not supported on html5, always `-1`). */
	public var spuTrackCount(get, never):Int;

	/** Selected subtitle track (not supported on html5, always `-1`). */
	public var spuTrack(get, set):Int;

	/** Event triggered when the media is opening. */
	public var onOpening(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when playback starts. */
	public var onPlaying(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when playback stops. */
	public var onStopped(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when playback is paused. */
	public var onPaused(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the end of the media is reached. */
	public var onEndReached(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when an error occurs. */
	public var onEncounteredError(default, null):Event<String->Void> = new Event<String->Void>();

	/** Event triggered when the time changes. */
	public var onTimeChanged(default, null):Event<Int64->Void> = new Event<Int64->Void>();

	/** Event triggered when the position changes. */
	#if cpp
	public var onPositionChanged(default, null):Event<Single->Void> = new Event<Single->Void>();
	#else
	public var onPositionChanged(default, null):Event<Float->Void> = new Event<Float->Void>();
	#end

	/** Event triggered when the length changes. */
	public var onLengthChanged(default, null):Event<Int64->Void> = new Event<Int64->Void>();

	/** Event triggered when the video format setup is initialized. */
	public var onVideoFormatSetup(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the media format setup is initialized. */
	@:deprecated('onFormatSetup is deprecated, use onVideoFormatSetup instead')
	public var onFormatSetup(get, never):Event<Void->Void>;

	/** Event triggered when a new Elementary Stream (ES) is added. */
	public var onESAdded(default, null):Event<Int->Int->Void> = new Event<Int->Int->Void>();

	/** Event triggered when an Elementary Stream (ES) is deleted. */
	public var onESDeleted(default, null):Event<Int->Int->Void> = new Event<Int->Int->Void>();

	/** Event triggered when an Elementary Stream (ES) is selected. */
	public var onESSelected(default, null):Event<Int->Int->Void> = new Event<Int->Int->Void>();

	/** Event triggered when the media is corked. */
	public var onCorked(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the media is uncorked. */
	public var onUncorked(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the media changes. */
	#if cpp
	public var onMediaChanged(default, null):Event<Media->Void> = new Event<Media->Void>();
	#else
	public var onMediaChanged(default, null):Event<Dynamic->Void> = new Event<Dynamic->Void>();
	#end

	/** Event triggered when the media metadata changes. */
	public var onMediaMetaChanged(default, null):Event<Int->Void> = new Event<Int->Void>();

	/** Event triggered when the media is parsed. */
	public var onMediaParsedChanged(default, null):Event<Int->Void> = new Event<Int->Void>();

	/** Event triggered when a media subitem is added. */
	#if cpp
	public var onMediaSubItemAdded(default, null):Event<Media->Void> = new Event<Media->Void>();
	#else
	public var onMediaSubItemAdded(default, null):Event<Dynamic->Void> = new Event<Dynamic->Void>();
	#end

	/** Event triggered when the media duration changes. */
	public var onMediaDurationChanged(default, null):Event<Int64->Void> = new Event<Int64->Void>();

	/** Event triggered when a media subitem tree is added. */
	#if cpp
	public var onMediaSubItemTreeAdded(default, null):Event<Media->Void> = new Event<Media->Void>();
	#else
	public var onMediaSubItemTreeAdded(default, null):Event<Dynamic->Void> = new Event<Dynamic->Void>();
	#end

	/** Event triggered when the audio format setup is initialized. */
	public var onAudioFormatSetup(default, null):Event<Void->Void> = new Event<Void->Void>();

	@:noCompletion
	#if cpp
	private var __backend:LibVLCVideo;
	#else
	private var __backend:HTML5Video;
	#end

	/**
	 * Initializes a Video object.
	 * 
	 * @param instance (Optional) The instance of LibVLC to be used for this Video object (ignored on html5).
	 * @param smoothing Whether or not the object is smoothed when scaled.
	 */
	public function new(?instance:#if cpp Instance #else Dynamic #end, smoothing:Bool = true):Void
	{
		super(new BitmapData(1, 1, true, 0x000000), NEVER, smoothing);

		#if cpp
		__backend = new LibVLCVideo(this, instance);
		#else
		__backend = new HTML5Video(this, instance);
		#end
	}

	/**
	 * Loads a media from the specified location.
	 * 
	 * @param location The location of the media file or stream.
	 * @param options Additional options to configure the media.
	 * @return `true` if the media was loaded successfully, `false` otherwise.
	 */
	public function load(location:Location, ?options:Array<String>):Bool
	{
		return __backend.load(location, options);
	}

	/**
	 * Precaches a media from the specified location.
	 *
	 * Unlike `load()`, this function temporarily starts playback after loading
	 * the media, causing it to be opened and prepared by the media player so it
	 * can begin playback more quickly later.
	 *
	 * The media is automatically paused once initialization is complete.
	 * 
	 * @param location The location of the media file or stream.
	 * @param options Additional options to configure the media.
	 * @return `true` if the media was loaded successfully, `false` otherwise.
	 */
	public function precache(location:Location, ?options:Array<String>):Bool
	{
		return __backend.precache(location, options);
	}

	/**
	 * Starts playback.
	 *
	 * @return `true` if playback started successfully, `false` otherwise.
	 */
	public function play():Bool
	{
		return __backend.play();
	}

	/** Stops playback. */
	public function stop():Void
	{
		__backend.stop();
	}

	/** Pauses playback. */
	public function pause():Void
	{
		__backend.pause();
	}

	/** Resumes playback. */
	public function resume():Void
	{
		__backend.resume();
	}

	/** Toggles the pause state. */
	public function togglePaused():Void
	{
		__backend.togglePaused();
	}

	/** Frees the memory that is used to store the Video object. */
	public function dispose():Void
	{
		__backend.dispose();

		if (bitmapData != null)
		{
			bitmapData.dispose();

			@:nullSafety(Off)
			bitmapData = null;
		}
	}

	/**
	 * Loads a media subitem from the current media's subitems list at the specified index (not supported on html5, always returns `false`).
	 *
	 * @param index The index of the subitem to load.
	 * @param options Additional options to configure the loaded subitem.
	 * @return `true` if the subitem was loaded successfully, `false` otherwise.
	 */
	public function loadFromSubItem(index:Int, ?options:Array<String>):Bool
	{
		return __backend.loadFromSubItem(index, options);
	}

	/**
	 * Parses the current media item with the specified options (not supported on html5, always returns `false`).
	 *
	 * @param parse_flag The parsing option.
	 * @param timeout The timeout in milliseconds.
	 * @return `true` if parsing succeeded, `false` otherwise.
	 */
	public function parseWithOptions(parse_flag:Int, timeout:Int):Bool
	{
		return __backend.parseWithOptions(parse_flag, timeout);
	}

	/** Stops parsing the current media item (not supported on html5, does nothing). */
	public function parseStop():Void
	{
		__backend.parseStop();
	}

	/**
	 * Adds a slave to the current media player (not supported on html5, always returns `false`).
	 *
	 * @param type The slave type.
	 * @param location location of the slave.
	 * @param select `true` if this slave should be selected when it's loaded.
	 * @return `true` on success, `false` otherwise.
	 */
	public function addSlave(type:Int, location:String, select:Bool):Bool
	{
		return __backend.addSlave(type, location, select);
	}

	/**
	 * Gets the description of available audio tracks of the current media player (not supported on html5, always returns an empty array).
	 *
	 * @return The list containing descriptions of available audio tracks.
	 */
	#if cpp
	public function getVideoDescription():Array<TrackDescription>
	#else
	public function getVideoDescription():Array<Dynamic>
	#end
	{
		return __backend.getVideoDescription();
	}

	/**
	 * Gets the description of available audio tracks of the current media player (not supported on html5, always returns an empty array).
	 *
	 * @return The list containing descriptions of available audio tracks.
	 */
	#if cpp
	public function getAudioDescription():Array<TrackDescription>
	#else
	public function getAudioDescription():Array<Dynamic>
	#end
	{
		return __backend.getAudioDescription();
	}

	/**
	 * Gets the description of available available video subtitles of the current media player (not supported on html5, always returns an empty array).
	 * 
	 * @return The list containing descriptions of available available video subtitles.
	 */
	#if cpp
	public function getSpuDescription():Array<TrackDescription>
	#else
	public function getSpuDescription():Array<Dynamic>
	#end
	{
		return __backend.getSpuDescription();
	}

	/**
	 * Retrieves metadata for the current media item (not supported on html5, always returns `null`).
	 * 
	 * @param e_meta The metadata type.
	 * @return The metadata value as a string, or `null` if not available.
	 */
	public function getMeta(e_meta:Int):Null<String>
	{
		return __backend.getMeta(e_meta);
	}

	/**
	 * Sets metadata for the current media item (not supported on html5, does nothing).
	 * 
	 * @param e_meta The metadata type.
	 * @param value The metadata value.
	 */
	public function setMeta(e_meta:Int, value:String):Void
	{
		__backend.setMeta(e_meta, value);
	}

	/**
	 * Saves the metadata of the current media item (not supported on html5, always returns `false`).
	 * 
	 * @return `true` if the metadata was saved successfully, `false` otherwise.
	 */
	public function saveMeta():Bool
	{
		return __backend.saveMeta();
	}

	@:noCompletion
	private function get_mrl():Null<String>
	{
		return __backend.getMrl();
	}

	@:noCompletion
	private function get_duration():Int64
	{
		return __backend.getDuration();
	}

	@:noCompletion
	#if cpp
	private function get_stats():Null<Stats>
	#else
	private function get_stats():Null<Dynamic>
	#end
	{
		return __backend.getStats();
	}

	@:noCompletion
	private function get_isPlaying():Bool
	{
		return __backend.getIsPlaying();
	}

	@:noCompletion
	private function get_length():Int64
	{
		return __backend.getLength();
	}

	@:noCompletion
	private function get_time():Int64
	{
		return __backend.getTime();
	}

	@:noCompletion
	private function set_time(value:Int64):Int64
	{
		return __backend.setTime(value);
	}

	@:noCompletion
	#if cpp
	private function get_position():Single
	#else
	private function get_position():Float
	#end
	{
		return __backend.getPosition();
	}

	@:noCompletion
	#if cpp
	private function set_position(value:Single):Single
	#else
	private function set_position(value:Float):Float
	#end
	{
		return __backend.setPosition(value);
	}

	@:noCompletion
	#if cpp
	private function get_rate():Single
	#else
	private function get_rate():Float
	#end
	{
		return __backend.getRate();
	}

	@:noCompletion
	#if cpp
	private function set_rate(value:Single):Single
	#else
	private function set_rate(value:Float):Float
	#end
	{
		return __backend.setRate(value);
	}

	@:noCompletion
	private function get_volume():Float
	{
		return __backend.getVolume();
	}

	@:noCompletion
	private function set_volume(value:Float):Float
	{
		return __backend.setVolume(value);
	}

	@:noCompletion
	private function get_isSeekable():Bool
	{
		return __backend.getIsSeekable();
	}

	@:noCompletion
	private function get_videoTrackCount():Int
	{
		return __backend.getVideoTrackCount();
	}

	@:noCompletion
	private function get_videoTrack():Int
	{
		return __backend.getVideoTrack();
	}

	@:noCompletion
	private function set_videoTrack(value:Int):Int
	{
		return __backend.setVideoTrack(value);
	}

	@:noCompletion
	private function get_audioTrackCount():Int
	{
		return __backend.getAudioTrackCount();
	}

	@:noCompletion
	private function get_audioTrack():Int
	{
		return __backend.getAudioTrack();
	}

	@:noCompletion
	private function set_audioTrack(value:Int):Int
	{
		return __backend.setAudioTrack(value);
	}

	@:noCompletion
	private function get_spuTrackCount():Int
	{
		return __backend.getSpuTrackCount();
	}

	@:noCompletion
	private function get_spuTrack():Int
	{
		return __backend.getSpuTrack();
	}

	@:noCompletion
	private function set_spuTrack(value:Int):Int
	{
		return __backend.setSpuTrack(value);
	}

	@:noCompletion
	private function get_onFormatSetup():Event<Void->Void>
	{
		return onVideoFormatSetup;
	}

	@:noCompletion
	private override function __enterFrame(event):Void
	{
		__backend.update();
	}

	@:noCompletion
	public function invalidateRender():Void
	{
		__setRenderDirty();
	}

	@:noCompletion
	private override function set_bitmapData(value:BitmapData):BitmapData
	{
		__bitmapData = value;
		__setRenderDirty();
		return __bitmapData;
	}
}
#end
