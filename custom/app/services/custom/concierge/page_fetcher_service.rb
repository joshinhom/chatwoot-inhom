class Custom::Concierge::PageFetcherService
  def initialize(url)
    @url = url
  end

  def call
    html = HTTParty.get(@url, timeout: 15).body
    doc = Nokogiri::HTML(html)
    doc.css('script, style, nav, footer').remove
    doc.text.gsub(/\s+/, ' ').strip
  end
end
