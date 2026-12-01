#
# This is a Shiny web application. You can run the application by clicking
# the 'Run App' button above.
#
# Find out more about building applications with Shiny here:
#
#    https://shiny.posit.co/
#

library(shiny)
library(dplyr)
library(ggplot2)
library(matrixStats)
library(bslib)
library(plotly)
library(pheatmap)
library(DBI)
#install.packages("RMariaDB")
library(RMariaDB)

#to connect to the database so that the r shiny accounts for further expansion
con <- dbConnect(
  RMariaDB::MariaDB(),
  dbname = "test",
  host = "127.0.0.1",
  port = 3306,
  user = "root",
  password = rstudioapi::askForPassword("MySQL password")
)

dbListTables(con)

plot1data <- DBI::dbGetQuery(con, "
  SELECT g.gene_symbol, a.allele_symbol, a.analysis_id, a.p_value,
         COALESCE(p.parameter_name, a.unlinked_parameter_name) AS parameter_name
  FROM analyses AS a
  JOIN genes AS g ON a.gene_accession_id = g.gene_accession_id
  LEFT JOIN parameters AS p ON a.parameter_stable_id = p.parameter_stable_id
")

plot2data <- DBI::dbGetQuery(con, "
  SELECT g.gene_symbol, a.allele_symbol, a.p_value,
         COALESCE(p.parameter_name, a.unlinked_parameter_name) AS parameter_name
  FROM analyses AS a
  JOIN genes AS g ON a.gene_accession_id = g.gene_accession_id
  LEFT JOIN parameters AS p ON a.parameter_stable_id = p.parameter_stable_id
")

plot3data <- DBI::dbGetQuery(con, "
  SELECT g.gene_symbol, a.p_value,
         COALESCE(p.parameter_name, a.unlinked_parameter_name) AS parameter_name
  FROM analyses AS a
  JOIN genes AS g ON a.gene_accession_id = g.gene_accession_id
  LEFT JOIN parameters AS p ON a.parameter_stable_id = p.parameter_stable_id
")

DBI::dbDisconnect(con)

#if for whatever reason the above doesn't work uncomment the below and line 222
#and then comment lines 68, 69, and 221

#dat_test <- read.csv("../../data/processed/clean_group6_data/final_clean_data.csv")
#gene_list <- unique(dat_test$gene_symbol)
#parameter_list <- unique(dat_test$parameter_name) 


#this is definitions for later
gene_list <- unique(plot1data$gene_symbol)
parameter_list <- unique(plot2data$parameter_name)

#plots that get called later
plot_data <- function(data, Gene_plot_choice, Allele_plot_choice) {
  filtered_dat_gene <- data %>%
    filter(gene_symbol == Gene_plot_choice,
           allele_symbol == Allele_plot_choice) %>%
    arrange(p_value, analysis_id) %>%
    mutate(
      analysis_id = factor(analysis_id, levels = rev(analysis_id))
    )
  ggplot(filtered_dat_gene, aes(x=p_value, y=analysis_id)) +
    geom_col(data = subset(filtered_dat_gene, !is.na(p_value)),
      fill = "grey50") +
    geom_text(data = subset(filtered_dat_gene, is.na(p_value)),
              aes(x = 0.1, label = "NA"),
              hjust = 0, color = "#222222")
  scale_y_discrete(
    breaks = filtered_dat_gene$analysis_id,
    labels = filtered_dat_gene$parameter_name) +
    labs(x = "P-value", y = "Parameter Name") +
    ggtitle(paste("Statisical Scores of Phenotype for", Gene_plot_choice, "Knockout", sep=" ", collapse=NULL))+
    geom_vline(aes(xintercept = 0.05), color = "red", linetype = "dashed", linewidth = 1)+
    annotate("text", x=0.08, y=2, label="p=0.05", angle=90, size=5, color="red")+
    #scale_fill_manual(name = "p_value"> 0.05, values = "red", "grey50") #this is a try at getting the bars that are significant to change color so it is even more obvious
    theme_minimal() +
    theme(axis.text.y = element_text(size = 10, colour = "#222222"))
}

# Define UI for application
ui <- page_sidebar(
  
  # Application title
  titlePanel("Group 6 Shiny Page"),
  #sidebar in collapsible panel with then inputs for each further colapsable panel
  sidebar = sidebar(
    bg = "white",
    accordion(
      accordion_panel(
        "Gene knockout",
        selectInput("Gene_choice",
                    "Gene",
                    choices = gene_list),
        selectInput("Allele_choice",
                    "Knockout allele",
                    choices = NULL)
      ),
      accordion_panel(
        "Phenotype comparison",
        selectInput("Phenotype_choice",
                    "Phenotype",
                    choices = parameter_list)
      ),
      accordion_panel(
        "Gene clustering",
        sliderInput("P_group", 
                    "P_value Slider",
                    min = 0,
                    max = 1,
                    value = c(0,0.05)),
        selectInput("Gene_choice2",
                    "Phenotypes to compare",
                    choices = parameter_list,
                    multiple = TRUE)
      )
    )),
  #main page portion made so graphs are collapsible
  accordion(
    accordion_panel( "Statisical Scores by Gene Knockout",
                     uiOutput("plot1_ui")
    ),
    accordion_panel("Mice by Selected Phenotype",
                    uiOutput("plot2_ui")
    ),
    accordion_panel("Phenotype Scores",
                    plotOutput("heatmap", width = "100%", height = "1200px")
    ),
  )
)



# Define server logic
server <- function(input, output, session) {
  plot_height <- function(n, spacing) {
    paste0(max(450, n * spacing), "px")
  }
  
  output$plot1_ui <- renderUI({
    req(input$Gene_choice, input$Allele_choice)
    n <- sum(plot1data$gene_symbol == input$Gene_choice &
               plot1data$allele_symbol == input$Allele_choice &
               !is.na(plot1data$p_value), na.rm = TRUE)
    plotOutput("plot_data", width = "100%",
               height = plot_height(n, 12))
  })
  
  output$plot2_ui <- renderUI({
    req(input$Phenotype_choice)
    genes <- unique(plot2data$gene_symbol[
      plot2data$parameter_name == input$Phenotype_choice &
        !is.na(plot2data$p_value)
    ])
    plotlyOutput("phenotype_stat", width = "100%",
                 height = plot_height(length(genes), 22))
  })
  
  observeEvent(input$Gene_choice, {
    updateSelectInput(session, "Allele_choice",
                      choices = unique(plot1data$allele_symbol[
                        plot1data$gene_symbol == input$Gene_choice &
                          !is.na(plot1data$allele_symbol)
                      ]))
  })
  #output plots 1&2
  output$plot_data <- renderPlot({
    req(input$Gene_choice, input$Allele_choice)
    plot_data(plot1data, input$Gene_choice, input$Allele_choice)
  })
  
  output$phenotype_stat <- renderPlotly({
    filtered_dat_phen <- plot2data %>%
      filter(parameter_name == input$Phenotype_choice, !is.na(p_value))
    validate(need(nrow(filtered_dat_phen) > 0,
                  "No p-value available for this phenotype"))
    
    plot_ly(
      filtered_dat_phen,
      x = ~p_value, y = ~gene_symbol,
      color = ~factor(p_value < 0.05),
      colors = c("FALSE" = "#1565C0", "TRUE" = "#D62828"),
      type = "scatter", mode = "markers",
      text = ~paste0("Gene: ", gene_symbol,
                     "<br>Allele: ", allele_symbol,
                     "<br>P-value: ", p_value),
      hoverinfo = "text"
    ) %>%
      layout(title = "Statistical Scores for Selected Phenotype",
        showlegend = FALSE,
        xaxis = list(
          range = c(0, min(1, max(0.05, filtered_dat_phen$p_value * 1.05,na.rm = TRUE)))
        ),
        yaxis = list(
          categoryorder = "category decending",
          tickmode = "array",
          tickvals = sort(unique(filtered_dat_phen$gene_symbol))
        )
      )
  })
  #filter data for plot 3    
  filteredData_heat <- reactive({
    req(input$P_group, input$Gene_choice2)
    subset(plot3data, p_value >= input$P_group[1] & p_value <=input$P_group[2] & is.element(parameter_name, input$Gene_choice2))
    #subset(dat_test, p_value >= input$P_group[1] & p_value <=input$P_group[2] & is.element(parameter_name, input$Gene_choice2))
  })
  #output plot 3
  output$heatmap <- renderPlot({
    heatmap_data <- filteredData_heat()
    heatmap_data <- aggregate(p_value ~ gene_symbol + parameter_name, heatmap_data, median)
    heatmap_data <- reshape(heatmap_data, idvar = "gene_symbol",
                  timevar = "parameter_name", direction = "wide")
    heatmap_data <- heatmap_data[complete.cases(heatmap_data), ]
    
    validate(need(nrow(heatmap_data) >= 2, "no enough data"))
    
    heatmap_matrix <- as.matrix(heatmap_data[, -1])
    rownames(heatmap_matrix) <- heatmap_data$gene_symbol
    
    pheatmap(heatmap_matrix,
             scale = "none",
             color = colorRampPalette(c("#08306B", "#6BAED6", "#EFF3FF"))(100),
             cluster_rows = TRUE,
             cluster_cols = FALSE,
             main = "Phenotype p-values")
  })
}


# Run the application 
shinyApp(ui = ui, server = server)