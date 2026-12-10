package hxvlc.openfl;

#if (openfl && (cpp || html5))
import lime.utils.UInt8Array;
#if html5
import js.html.VideoElement;
#end

import openfl.display3D.Context3D;
import openfl.display3D.textures.TextureBase;

/** This class is a texture that extends TextureBase for efficient video frame rendering. */
@:access(openfl.display3D.Context3D)
class Texture extends TextureBase
{
	@:noCompletion
	private var __frameSize:Int = 0;

	/**
	 * Initializes a Texture object.
	 * 
	 * @param context The context to use for texture operations.
	 * @param width The width dimension to allocate for the texture.
	 * @param height The height dimension to allocate for the texture.
	 */
	public function new(context:Context3D, width:Int, height:Int):Void
	{
		super(context);

		__width = width;

		__height = height;

		#if (lime_opengl || lime_opengles || lime_webgl)
		__textureTarget = __context.gl.TEXTURE_2D;
		#end

		__frameSize = width * height * 4;

		#if (lime_opengl || lime_opengles || lime_webgl)
		__context.__bindGLTexture2D(__textureID);

		@:nullSafety(Off)
		{
			__context.gl.texImage2D(__textureTarget, 0, __internalFormat, __width, __height, 0, __format, __context.gl.UNSIGNED_BYTE, new UInt8Array(__frameSize));

			__context.__bindGLTexture2D(null);
		}

		#if openfl_funkin
		__getFramebuffer(false, 0, 0);
		#else
		__getGLFramebuffer(false, 0, 0);
		#end
		#elseif lime_bgfx
		__textureID = __context.bgfx.createTexture2D(__width, __height, false, 1, __internalFormat, __context.bgfx.TEXTURE_RT, null);
		#end
	}

	#if cpp
	/**
	 * Updates the texture content with new data from a typed array.
	 * 
	 * @param data The new pixel data.
	 */
	public function uploadFromTypedArray(data:UInt8Array):Void
	{
		if (data.length != __frameSize)
			return;

		#if (lime_opengl || lime_opengles)
		__context.__bindGLTexture2D(__textureID);

		__context.gl.texSubImage2D(__textureTarget, 0, 0, 0, __width, __height, __format, __context.gl.UNSIGNED_BYTE, data);

		@:nullSafety(Off)
		__context.__bindGLTexture2D(null);
		#elseif lime_bgfx
		__context.bgfx.updateTexture2D(__textureID, 0, 0, 0, 0, __width, __height, __context.bgfx.copy(data));
		#end
	}
	#elseif html5
	/**
	 * Updates the texture content with new data from a HTML5 video element texture.
	 * 
	 * @param data The new pixel data.
	 */
	public function uploadFromVideoElement(video:VideoElement):Void
	{
		if (video.readyState < 2 || video.videoWidth != __width || video.videoHeight != __height)
			return;

		__context.__bindGLTexture2D(__textureID);

		js.Syntax.code("{0}.texSubImage2D({1}, 0, 0, 0, {2}, {3}, {4})", __context.gl, __textureTarget, __format, __context.gl.UNSIGNED_BYTE, video);

		@:nullSafety(Off)
		__context.__bindGLTexture2D(null);
	}
	#end

	@:noCompletion
	private override function __setSamplerState(state:openfl.display._internal.SamplerState):Bool
	{
		if (super.__setSamplerState(state))
		{
			#if (openfl_funkin && lime_bgfx)
			if (state != null && state.filter != null)
			{
				switch (state.filter)
				{
					case ANISOTROPIC2X, ANISOTROPIC4X, ANISOTROPIC8X, ANISOTROPIC16X:
						__samplerStateFlags |= __context.bgfx.SAMPLER_MAG_ANISOTROPIC;
						__samplerStateFlags |= __context.bgfx.SAMPLER_MIN_ANISOTROPIC;
					default:
				}
			}
			#elseif (openfl_funkin && lime_webgl)
			if (__context.__maxTextureMaxAnisotropy != 0)
			{
				var aniso:Float = 1;

				if (state != null && state.filter != null)
				{
					switch (state.filter)
					{
						case ANISOTROPIC2X:
							aniso = 2;
						case ANISOTROPIC4X:
							aniso = 4;
						case ANISOTROPIC8X:
							aniso = 8;
						case ANISOTROPIC16X:
							aniso = 16;
						default:
							aniso = 1;
					}
				}

				if (aniso > __context.__maxTextureMaxAnisotropy)
					aniso = __context.__maxTextureMaxAnisotropy;

				__context.gl.texParameterf(__textureTarget, __context.__textureMaxAnisotropy, aniso);
			}
			#else
			if (Context3D.__glMaxTextureMaxAnisotropy != 0)
			{
				var aniso:Int = -1;

				if (state != null && state.filter != null)
				{
					switch (state.filter)
					{
						case ANISOTROPIC2X:
							aniso = 2;
						case ANISOTROPIC4X:
							aniso = 4;
						case ANISOTROPIC8X:
							aniso = 8;
						case ANISOTROPIC16X:
							aniso = 16;
						default:
							aniso = 1;
					}
				}

				if (aniso > Context3D.__glMaxTextureMaxAnisotropy)
					aniso = Context3D.__glMaxTextureMaxAnisotropy;

				__context.gl.texParameterf(__context.gl.TEXTURE_2D, Context3D.__glTextureMaxAnisotropy, aniso);
			}
			#end

			return true;
		}

		return false;
	}
}
#end
