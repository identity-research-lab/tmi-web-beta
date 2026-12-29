# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).

["Age", "Beliefs", "Belonging", "Coping", "Disability", "Economics", "Education", "Futures", "Gender", "Generation", "Joy", "Neurodiversity", "Pronouns", "Race/Ethnicity", "Sexuality", "More"].each do |dimension_name|
  Dimension.find_or_create_by!(name: dimension_name)
end

Project.create
Researcher.create

