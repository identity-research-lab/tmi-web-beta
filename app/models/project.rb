class Project

  require 'csv'

  include ActiveGraph::Node

  property :name, default: "Untitled Project"
  property :researcher, default: "Unspecified Researcher"
  property :description, default: "No description."
  property :csv_data
  property :participant_id_field, default: "ResponseId"
  property :created_at, type: DateTime
  property :updated_at, type: DateTime
  property :refresh_started_at, type: DateTime
  property :refreshed_at, type: DateTime
  property :refresh_in_progress, type: Boolean, default: false
  property :has_pending_changes, type: Boolean, default: false

  validates :name, presence: true
  validates :name, uniqueness: true

  has_many :in, :survey_items, type: :HasProject, model_class: "SurveyItem"
  has_many :in, :survey_responses, type: :HasProject, model_class: "SurveyResponse"
  has_many :out, :events, type: :HasEvent, model_class: "Event"
  has_many :out, :memos, type: :HasMemo, model_class: "Memo"

  def formatted_identifier
    self.name
  end

  def active_fields
    @active_fields ||= self.survey_items.where(is_active: true)
  end

  def survey_fields
    CSV.parse(self.csv_data, headers: true).headers.reject{ |f| f == self.participant_id_field }
  end

  def create_survey_items_from_csv
    questions = CSV.parse(self.csv_data, headers: true).first
    survey_fields.each_with_index do |field,i|
      survey_item = survey_items.find_or_create_by(csv_header: field, identifier: i + 1, label: field.gsub(/\-\_/, " ").titleize)
      survey_item.prompt = questions[field]
      survey_item.dimension = Dimension.find_by(name: field.gsub("_","/").titleize)
      survey_item.save
    end
    Event.create(project: self, name: "Survey items", description: "Survey items refreshed from upload.")
  end

  def create_survey_responses_from_csv
      self.update_attributes(refresh_started_at: DateTime.now)
  #    Services::ImportFromCsv.perform(self.id)
      PopulateSurveyResponsesJob.perform_later(project_id: self.id)
      Event.create(project: self, name: "Survey responses", description: "Survey responses import started.")
    end
  
  def progress
    rows = CSV.parse(self.csv_data, headers: true).count
    return 0 unless rows > 0
    return 100 unless self.refresh_in_progress
    updated = Persona.as(:p).where('p.updated_at > $date', date: self.refresh_started_at.to_i).count
    return (updated / rows.to_f * 100).round(0)
  end

  def status
    return "Setup required" unless active_fields.any? && SurveyResponse.count > 0
    return "Ready for analysis" unless Code.count > 0
    return "Analysis underway"
  end
  
  def update_survey_item_identifiers
    survey_fields.each_with_index do |field,i|
      survey_item = survey_items.find_by(csv_header: field)
      survey_item.update_attributes(identifier: i + 1)
    end
  end

end
