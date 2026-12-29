module Services

	require 'csv'

	# Upserts/merges data as CSV file is imported, meaning that this operation is non-destructive and will not re-import existing data.

	class ImportFromCsv

		attr_accessor :project
		attr_accessor :record

		# Parse the project's CSV field to create or update Persona and SurveyResponse items
		def self.perform(project_id)
			return unless project = Project.find(project_id)
			return unless project.participant_id_field.present?
			return unless project.csv_data.present?
      
			begin
				project.update_attributes(refresh_in_progress: true)
        project.create_survey_items_from_csv
				survey_items = project.active_fields

				records = CSV.parse(project.csv_data, headers: true)
				persona_index_base = Persona.count + 1
        
				# Create personas from records
				records[1..-1].each_with_index do |record, i|
					persona = Persona.find_by(participant_id: record[project.participant_id_field])
					persona ||= Persona.create!(participant_id: record[project.participant_id_field], identifier: (persona_index_base).to_s.rjust(4, "0"))
          persona_index_base += 1
					survey_items.each do |survey_item|
						next unless value = record[survey_item.csv_header]
						survey_response = SurveyResponse.find_or_initialize_by(
							persona: persona,
							survey_item: survey_item
						)
						next if survey_response.value == value
						survey_response.dimension = survey_item.dimension
						survey_response.value = value
						survey_response.save!
					end
          persona.touch
				end
				project.update_attributes(refreshed_at: DateTime.now, refresh_in_progress: false)
				Event.create(project: project, name: "Survey responses", description: "Survey responses import completed, #{records.count} cases refreshed.")
			rescue StandardError => exception
				Rails.logger.error("#{exception.inspect}\n#{exception.backtrace[0..3].to_s}")
				project.update_attributes(refresh_in_progress: false, has_pending_changes: false)
				Event.create(project: project, name: "Survey responses", description: "Survey responses import failed: #{exception.inspect}")
			end
		end

	end
end
