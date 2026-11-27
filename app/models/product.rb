class Product < ApplicationRecord
  belongs_to :category
  has_many :reviews, dependent: :destroy
  has_many :line_items, dependent: :destroy
  # Товар, що вже є в замовленнях, видаляти не можна (історія замовлень має зберігатись)
  has_many :order_items, dependent: :restrict_with_error

  has_one :product_image, dependent: :delete

  ALLOWED_IMAGE_TYPES = %w[image/jpeg image/png image/webp image/gif].freeze
  MAX_IMAGE_SIZE = 3.megabytes

  attr_reader :image_file
  validate :validate_image_file

  after_save :persist_image_file

  validates :name, presence: true
  validates :price, numericality: { greater_than: 0 }
  validates :stock_quantity, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :sku, uniqueness: true, allow_blank: true

  scope :in_category, ->(id) { where(category_id: id) if id.present? }
  scope :search, ->(q) { where("products.name LIKE ?", "%#{sanitize_sql_like(q.strip)}%") if q.present? }
  scope :in_stock, -> { where("stock_quantity > 0") }

  # Середня оцінка: SQL-агрегація AVG, одне число замість завантаження всіх відгуків
  def average_rating
    reviews.average(:rating)&.to_f&.round(1)
  end

  def image_file=(file)
    @image_file = file.presence
  end

  # Джерело картинки: завантажений файл (з БД) → посилання → nil (показується дефолтна 🎣)
  def image_src
    if image_content_type.present?
      Rails.application.routes.url_helpers.image_product_path(self, v: updated_at.to_i)
    else
      image_url.presence
    end
  end

  def in_stock?
    stock_quantity.positive?
  end

  private

  # Усі фото приводяться до єдиного розміру 800x800 (обрізка по центру) у JPEG.
  # Якщо libvips недоступний — зберігається оригінал (CSS все одно вирівняє розмір).
  IMAGE_SIZE = 800

  def normalize_image(file)
    require "image_processing/vips"
    out = ImageProcessing::Vips.source(file.tempfile || file.path)
                               .resize_to_fill(IMAGE_SIZE, IMAGE_SIZE)
                               .convert("jpg").saver(quality: 85).call
    [File.binread(out.path), "image/jpeg"]
  rescue LoadError, StandardError => e
    Rails.logger.warn("Image normalize skipped: #{e.class}: #{e.message}")
    file.rewind
    [file.read, file.content_type]
  end

  def validate_image_file
    return unless image_file
    unless ALLOWED_IMAGE_TYPES.include?(image_file.content_type)
      errors.add(:base, "Фото має бути JPG, PNG, WEBP або GIF")
    end
    errors.add(:base, "Фото завелике (максимум 3 МБ)") if image_file.size > MAX_IMAGE_SIZE
  end

  def persist_image_file
    return unless image_file
    record = product_image || build_product_image
    data, type = normalize_image(image_file)
    record.update!(data: data)
    update_columns(image_content_type: type, updated_at: Time.current)
    @image_file = nil
  end
end
