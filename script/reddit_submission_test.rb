require 'minitest/autorun'
require_relative '../lib/reddit/submission'

class RedditSubmissionTest < Minitest::Test
  def test_gallery_returns_available_sources_in_display_order
    items = %w[photo missing removed animation empty video].map { |id| { 'media_id' => id } }
    post = Reddit::Submission.new(
      'is_gallery' => true,
      'gallery_data' => { 'items' => items },
      'media_metadata' => {
        'video' => { 'status' => 'valid', 's' => { 'mp4' => 'clip.mp4' } },
        'removed' => { 'status' => 'failed', 's' => { 'u' => 'removed.jpg' } },
        'animation' => { 'status' => 'valid', 's' => { 'gif' => 'loop.gif', 'mp4' => 'loop.mp4' } },
        'empty' => { 'status' => 'valid' },
        'photo' => { 'status' => 'valid', 's' => { 'u' => 'photo.jpg' } }
      }
    )

    assert_equal %w[photo.jpg loop.gif clip.mp4], post.gallery_urls
    assert post.reddit_hosted_media?
  end

  def test_gallery_without_items_or_metadata_is_empty
    assert_empty Reddit::Submission.new('is_gallery' => true).gallery_urls

    gallery = { 'items' => [{ 'media_id' => 'photo' }] }
    post = Reddit::Submission.new('is_gallery' => true, 'gallery_data' => gallery)
    assert_empty post.gallery_urls
  end

  def test_gif_uses_the_unescaped_mp4_preview
    source = { 'url' => 'https://preview.redd.it/loop.mp4?a=1&amp;b=2' }
    image = { 'variants' => { 'mp4' => { 'source' => source } } }
    post = Reddit::Submission.new('url' => 'https://i.redd.it/loop.GIF', 'preview' => { 'images' => [image] })

    assert post.gif?
    assert_equal 'https://preview.redd.it/loop.mp4?a=1&b=2', post.gif_video_url
  end

  def test_gif_without_a_preview_falls_back_to_the_destination_url
    post = Reddit::Submission.new(
      'url' => 'https://www.reddit.com/r/pics/comments/abc',
      'url_overridden_by_dest' => 'https://i.redd.it/loop.gif'
    )

    assert post.gif?
    assert_equal 'https://i.redd.it/loop.gif', post.gif_video_url
  end

  def test_video_prefers_secure_media
    secure = { 'fallback_url' => 'https://v.redd.it/clip/secure.mp4' }
    post = Reddit::Submission.new(
      'is_video' => true,
      'secure_media' => { 'reddit_video' => secure },
      'media' => { 'reddit_video' => { 'fallback_url' => 'https://v.redd.it/clip/other.mp4' } }
    )

    assert_equal secure, post.reddit_video
    assert post.reddit_hosted_media?
  end

  def test_video_falls_back_to_media_when_secure_video_is_missing
    video = { 'fallback_url' => 'https://v.redd.it/clip/video.mp4' }
    post = Reddit::Submission.new('is_video' => true, 'secure_media' => {}, 'media' => { 'reddit_video' => video })

    assert_equal video, post.reddit_video
  end

  def test_only_reddit_image_domains_are_treated_as_hosted_images
    assert Reddit::Submission.new('domain' => 'i.redd.it').reddit_hosted_media?
    assert Reddit::Submission.new('domain' => 'preview.redd.it').reddit_hosted_media?
    external = Reddit::Submission.new('domain' => 'example.com', 'url' => 'https://example.com/photo.jpg')
    refute external.gif?
    refute external.reddit_hosted_media?
  end
end
