class ProductsController < ApplicationController
  PER_PAGE = 6

  def index
    @categories = Category.ordered
    @current_category = Category.find_by(id: params[:category_id])
    @query = params[:q].to_s

    scope = Product.includes(:category).in_category(params[:category_id]).search(@query).order(:name)

    @total_count = scope.count
    @total_pages = [(@total_count / PER_PAGE.to_f).ceil, 1].max
    @page = params[:page].to_i.clamp(1, @total_pages)
    @products = scope.limit(PER_PAGE).offset((@page - 1) * PER_PAGE)
    # Рейтинги сторінки одним агрегатним запитом (без N+1)
    ids = @products.map(&:id)
    @ratings = Review.where(product_id: ids).group(:product_id).average(:rating)
    @review_counts = Review.where(product_id: ids).group(:product_id).count
  end

  def image
    product = Product.find(params[:id])
    record = product.product_image
    return head(:not_found) unless record
    expires_in 1.year, public: true
    send_data record.data, type: product.image_content_type, disposition: "inline"
  end

  def show
    @product = Product.includes(:category).find(params[:id])
    @reviews = @product.reviews.includes(:user).order(created_at: :desc)
  end
end
