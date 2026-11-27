class AddUploadedImagesToProducts < ActiveRecord::Migration[8.1]
  def change
    add_column :products, :image_content_type, :string

    create_table :product_images do |t|
      t.references :product, null: false, foreign_key: true, index: { unique: true }
      t.binary :data, null: false
      t.timestamps
    end
  end
end
