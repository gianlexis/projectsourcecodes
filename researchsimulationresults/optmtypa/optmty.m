%% ESS Social Welfare Auction Algorithm Comparison
% Optimality Analysis: GA, PSO, AUCGENPSO, and Nash Equilibrium
% Parameters: Utility Value vs. Number of Iterations
% Variable: Number of Households (10, 20, 30)

clear all; close all; clc;

%% ============================================================================
% 1. SYSTEM AND ALGORITHM PARAMETERS
% ============================================================================

% ESS Parameters
ESS_capacity = 5500;           % kWh (total community capacity)
max_allocation = 250;          % kWh (max per household)
min_allocation = 50;           % kWh (min per household)

% Time and Cost Parameters
time_slots = 96;               % 15-min intervals in 24 hours

% Load data (from provided dataset)
load_data = [
    2.32 3.72; 4.26 4.57; 4.3 5.805; 3.13 4.61; 4.76 6.25;
    3.9 5.73; 4.06 5.35; 4.17 5.2; 3.8 5.29; 3.79 4.94;
    4.03 5.182; 4.45 5.76; 5.71 6.82; 5.54 6.21; 4.49 5.42;
    2.83 3.96; 3.775 4.51; 4.9 5.67; 4.8 5.72; 3.9 4.94;
    3.836 4.81; 5.6 6.3; 4.03 4.97; 5.441 6.31; 4.23 5.09;
    4.38 5.21; 3.771 4.67; 3.806 4.89; 4.738 5.64; 5.44 6.23
];

% Algorithm Parameters - Base configuration
GA_params_base.population_size = 100;
GA_params_base.crossover_rate = 0.85;
GA_params_base.mutation_rate = 0.05;
GA_params_base.elitism = 5;

PSO_params_base.population_size = 100;
PSO_params_base.inertia = 0.7;
PSO_params_base.inertia_decay = 0.9;
PSO_params_base.min_inertia = 0.4;
PSO_params_base.c1 = 1.8;
PSO_params_base.c2 = 1.8;
PSO_params_base.velocity_clamping = 2.0;

AUCGENPSO_params_base.population_size = 100;
AUCGENPSO_params_base.wGA = 0.40;
AUCGENPSO_params_base.wPSO = 0.40;
AUCGENPSO_params_base.wAUC = 0.20;
AUCGENPSO_params_base.auction_interval = 50;

Nash_params_base.num_agents = 30;
Nash_params_base.epsilon_NE = 0.05;

% Generation limits per scenario
gen_limits = [50, 70, 90];  % For 10, 20, 30 households respectively

% Test scenarios
num_users_array = [10, 20, 30];
num_independent_runs = 25;
convergence_tolerance = 1e-6;

fprintf('\n========================================================================\n');
fprintf('ESS Social Welfare Auction - Algorithm Optimality Comparison\n');
fprintf('========================================================================\n');
fprintf('Comparing: GA, PSO, AUCGENPSO, and Nash Equilibrium\n');
fprintf('Performance Metrics: Utility Value vs. Number of Iterations\n');
fprintf('========================================================================\n\n');

%% ============================================================================
% 2. MAIN SIMULATION LOOP
% ============================================================================

results = struct();

for scenario_idx = 1:length(num_users_array)
    num_users = num_users_array(scenario_idx);
    fprintf('\n--- Scenario %d: %d Households ---\n', scenario_idx, num_users);
    
    % Set generation limit for this scenario
    max_gen_limit = gen_limits(scenario_idx);
    fprintf('  Generation limit: 10 to %d\n', max_gen_limit);
    
    % Configure parameters with scenario-specific generation limits
    GA_params = GA_params_base;
    GA_params.max_generations = max_gen_limit;
    
    PSO_params = PSO_params_base;
    PSO_params.max_iterations = max_gen_limit;
    
    AUCGENPSO_params = AUCGENPSO_params_base;
    AUCGENPSO_params.max_iterations = max_gen_limit;
    
    Nash_params = Nash_params_base;
    Nash_params.max_iterations = max_gen_limit;
    
    % Extract load data for current scenario
    current_load_data = load_data(1:num_users, :);
    avg_loads = current_load_data(:, 1);
    
    % Initialize storage for results
    GA_utility_all = zeros(GA_params.max_generations, num_independent_runs);
    GA_iterations_all = zeros(1, num_independent_runs);
    
    PSO_utility_all = zeros(PSO_params.max_iterations, num_independent_runs);
    PSO_iterations_all = zeros(1, num_independent_runs);
    
    AUCGENPSO_utility_all = zeros(AUCGENPSO_params.max_iterations, num_independent_runs);
    AUCGENPSO_iterations_all = zeros(1, num_independent_runs);
    
    Nash_utility_all = zeros(Nash_params.max_iterations, num_independent_runs);
    Nash_iterations_all = zeros(1, num_independent_runs);
    
    %% ---- Run Independent Tests ----
    for run = 1:num_independent_runs
        rng(run);
        
        % GENETIC ALGORITHM
        [GA_fit, GA_iter] = GA_WDP(num_users, avg_loads, ESS_capacity, GA_params, convergence_tolerance);
        GA_utility_all(1:GA_iter, run) = GA_fit(1:GA_iter);
        GA_iterations_all(run) = GA_iter;
        
        % PARTICLE SWARM OPTIMIZATION
        [PSO_fit, PSO_iter] = PSO_WDP(num_users, avg_loads, ESS_capacity, PSO_params, convergence_tolerance);
        PSO_utility_all(1:PSO_iter, run) = PSO_fit(1:PSO_iter);
        PSO_iterations_all(run) = PSO_iter;
        
        % AUCGENPSO (Hybrid)
        [AUCGENPSO_fit, AUCGENPSO_iter] = AUCGENPSO_WDP(num_users, avg_loads, ESS_capacity, AUCGENPSO_params, convergence_tolerance);
        AUCGENPSO_utility_all(1:AUCGENPSO_iter, run) = AUCGENPSO_fit(1:AUCGENPSO_iter);
        AUCGENPSO_iterations_all(run) = AUCGENPSO_iter;
        
        % NASH EQUILIBRIUM
        [Nash_fit, Nash_iter] = Nash_Equilibrium_WDP(num_users, avg_loads, ESS_capacity, Nash_params, convergence_tolerance);
        Nash_utility_all(1:Nash_iter, run) = Nash_fit(1:Nash_iter);
        Nash_iterations_all(run) = Nash_iter;
        
        if mod(run, 5) == 0
            fprintf('  Completed run %d/%d\n', run, num_independent_runs);
        end
    end
    
    %% ---- Process Results ----
    
    GA_mean_utility = mean(GA_utility_all, 2);
    PSO_mean_utility = mean(PSO_utility_all, 2);
    AUCGENPSO_mean_utility = mean(AUCGENPSO_utility_all, 2);
    Nash_mean_utility = mean(Nash_utility_all, 2);
    
    % Remove zero padding
    GA_valid_len = find(GA_mean_utility > 0, 1, 'last');
    PSO_valid_len = find(PSO_mean_utility > 0, 1, 'last');
    AUCGENPSO_valid_len = find(AUCGENPSO_mean_utility > 0, 1, 'last');
    Nash_valid_len = find(Nash_mean_utility > 0, 1, 'last');
    
    if isempty(GA_valid_len), GA_valid_len = 1; end
    if isempty(PSO_valid_len), PSO_valid_len = 1; end
    if isempty(AUCGENPSO_valid_len), AUCGENPSO_valid_len = 1; end
    if isempty(Nash_valid_len), Nash_valid_len = 1; end
    
    GA_mean_utility = GA_mean_utility(1:GA_valid_len);
    PSO_mean_utility = PSO_mean_utility(1:PSO_valid_len);
    AUCGENPSO_mean_utility = AUCGENPSO_mean_utility(1:AUCGENPSO_valid_len);
    Nash_mean_utility = Nash_mean_utility(1:Nash_valid_len);
    
    % Store results
    results(scenario_idx).num_users = num_users;
    results(scenario_idx).GA_mean_utility = GA_mean_utility;
    results(scenario_idx).PSO_mean_utility = PSO_mean_utility;
    results(scenario_idx).AUCGENPSO_mean_utility = AUCGENPSO_mean_utility;
    results(scenario_idx).Nash_mean_utility = Nash_mean_utility;
    
    results(scenario_idx).GA_iterations = GA_iterations_all;
    results(scenario_idx).PSO_iterations = PSO_iterations_all;
    results(scenario_idx).AUCGENPSO_iterations = AUCGENPSO_iterations_all;
    results(scenario_idx).Nash_iterations = Nash_iterations_all;
    
    % Print statistics
    fprintf('\n  === Statistics (Average over %d runs) ===\n', num_independent_runs);
    fprintf('  %-20s | %10s | %10s | %10s\n', 'Algorithm', 'Avg Iter', 'Final Utility', 'Std Dev');
    fprintf('  %s\n', repmat('-', 1, 60));
    fprintf('  %-20s | %10.2f | %10.4f | %10.4f\n', 'GA', ...
        mean(GA_iterations_all), mean(GA_utility_all(GA_valid_len, :)), std(GA_utility_all(GA_valid_len, :)));
    fprintf('  %-20s | %10.2f | %10.4f | %10.4f\n', 'PSO', ...
        mean(PSO_iterations_all), mean(PSO_utility_all(PSO_valid_len, :)), std(PSO_utility_all(PSO_valid_len, :)));
    fprintf('  %-20s | %10.2f | %10.4f | %10.4f\n', 'AUCGENPSO', ...
        mean(AUCGENPSO_iterations_all), mean(AUCGENPSO_utility_all(AUCGENPSO_valid_len, :)), std(AUCGENPSO_utility_all(AUCGENPSO_valid_len, :)));
    fprintf('  %-20s | %10.2f | %10.4f | %10.4f\n', 'Nash Equilibrium', ...
        mean(Nash_iterations_all), mean(Nash_utility_all(Nash_valid_len, :)), std(Nash_utility_all(Nash_valid_len, :)));
    
end

%% ============================================================================
% 3. PLOTTING - THREE SEPARATE STANDALONE GRAPHS
% ============================================================================

% Helper function for smooth line interpolation
smooth_line = @(x, factor) interp1(1:length(x), x, linspace(1, length(x), length(x)*factor), 'spline');

% Plot 1: 10 Households
figure('Position', [100, 100, 700, 500]);
hold on; grid on;

num_users = results(1).num_users;

% Smooth interpolation factor for aesthetics
smooth_factor = 3;

% GA line
GA_smooth = smooth_line(results(1).GA_mean_utility * 1000, smooth_factor);
plot(linspace(1, length(results(1).GA_mean_utility), length(GA_smooth)), GA_smooth, '-', 'LineWidth', 3, ...
     'DisplayName', 'GA', 'Color', [0.8500, 0.3250, 0.0980]);
scatter(1:length(results(1).GA_mean_utility), results(1).GA_mean_utility * 1000, 60, ...
     [0.8500, 0.3250, 0.0980], 'filled', 'o', 'MarkerEdgeColor', 'white', 'LineWidth', 1.5, 'HandleVisibility', 'off');

% PSO line
PSO_smooth = smooth_line(results(1).PSO_mean_utility * 1000, smooth_factor);
plot(linspace(1, length(results(1).PSO_mean_utility), length(PSO_smooth)), PSO_smooth, '-', 'LineWidth', 3, ...
     'DisplayName', 'PSO', 'Color', [0.9290, 0.6940, 0.1250]);
scatter(1:length(results(1).PSO_mean_utility), results(1).PSO_mean_utility * 1000, 60, ...
     [0.9290, 0.6940, 0.1250], 'filled', 's', 'MarkerEdgeColor', 'white', 'LineWidth', 1.5, 'HandleVisibility', 'off');

% AUCGENPSO line
AUCGENPSO_smooth = smooth_line(results(1).AUCGENPSO_mean_utility * 1000, smooth_factor);
plot(linspace(1, length(results(1).AUCGENPSO_mean_utility), length(AUCGENPSO_smooth)), AUCGENPSO_smooth, '-', 'LineWidth', 3, ...
     'DisplayName', 'AUCGENPSO', 'Color', [0.4660, 0.6740, 0.1880]);
scatter(1:length(results(1).AUCGENPSO_mean_utility), results(1).AUCGENPSO_mean_utility * 1000, 70, ...
     [0.4660, 0.6740, 0.1880], 'filled', '^', 'MarkerEdgeColor', 'white', 'LineWidth', 1.5, 'HandleVisibility', 'off');

% Nash Equilibrium line
Nash_smooth = smooth_line(results(1).Nash_mean_utility * 1000, smooth_factor);
plot(linspace(1, length(results(1).Nash_mean_utility), length(Nash_smooth)), Nash_smooth, '-', 'LineWidth', 3, ...
     'DisplayName', 'Nash Equilibrium', 'Color', [0.3010, 0.7450, 0.9330]);
scatter(1:length(results(1).Nash_mean_utility), results(1).Nash_mean_utility * 1000, 70, ...
     [0.3010, 0.7450, 0.9330], 'filled', 'd', 'MarkerEdgeColor', 'white', 'LineWidth', 1.5, 'HandleVisibility', 'off');

xlabel('Number of Iterations', 'FontSize', 13, 'FontWeight', 'bold');
ylabel('Utility Value', 'FontSize', 13, 'FontWeight', 'bold');
title(sprintf('%d Households', num_users), 'FontSize', 14, 'FontWeight', 'bold');
legend('Location', 'southeast', 'FontSize', 11, 'Box', 'on', 'LineWidth', 1.5);
set(gca, 'FontSize', 11, 'LineWidth', 1.5);
grid on; grid minor;
set(gca, 'GridAlpha', 0.3, 'MinorGridAlpha', 0.15);

% Plot 2: 20 Households
figure('Position', [820, 100, 700, 500]);
hold on; grid on;

num_users = results(2).num_users;

% GA line
GA_smooth = smooth_line(results(2).GA_mean_utility * 1000, smooth_factor);
plot(linspace(1, length(results(2).GA_mean_utility), length(GA_smooth)), GA_smooth, '-', 'LineWidth', 3, ...
     'DisplayName', 'GA', 'Color', [0.8500, 0.3250, 0.0980]);
scatter(1:length(results(2).GA_mean_utility), results(2).GA_mean_utility * 1000, 60, ...
     [0.8500, 0.3250, 0.0980], 'filled', 'o', 'MarkerEdgeColor', 'white', 'LineWidth', 1.5, 'HandleVisibility', 'off');

% PSO line
PSO_smooth = smooth_line(results(2).PSO_mean_utility * 1000, smooth_factor);
plot(linspace(1, length(results(2).PSO_mean_utility), length(PSO_smooth)), PSO_smooth, '-', 'LineWidth', 3, ...
     'DisplayName', 'PSO', 'Color', [0.9290, 0.6940, 0.1250]);
scatter(1:length(results(2).PSO_mean_utility), results(2).PSO_mean_utility * 1000, 60, ...
     [0.9290, 0.6940, 0.1250], 'filled', 's', 'MarkerEdgeColor', 'white', 'LineWidth', 1.5, 'HandleVisibility', 'off');

% AUCGENPSO line
AUCGENPSO_smooth = smooth_line(results(2).AUCGENPSO_mean_utility * 1000, smooth_factor);
plot(linspace(1, length(results(2).AUCGENPSO_mean_utility), length(AUCGENPSO_smooth)), AUCGENPSO_smooth, '-', 'LineWidth', 3, ...
     'DisplayName', 'AUCGENPSO', 'Color', [0.4660, 0.6740, 0.1880]);
scatter(1:length(results(2).AUCGENPSO_mean_utility), results(2).AUCGENPSO_mean_utility * 1000, 70, ...
     [0.4660, 0.6740, 0.1880], 'filled', '^', 'MarkerEdgeColor', 'white', 'LineWidth', 1.5, 'HandleVisibility', 'off');

% Nash Equilibrium line
Nash_smooth = smooth_line(results(2).Nash_mean_utility * 1000, smooth_factor);
plot(linspace(1, length(results(2).Nash_mean_utility), length(Nash_smooth)), Nash_smooth, '-', 'LineWidth', 3, ...
     'DisplayName', 'Nash Equilibrium', 'Color', [0.3010, 0.7450, 0.9330]);
scatter(1:length(results(2).Nash_mean_utility), results(2).Nash_mean_utility * 1000, 70, ...
     [0.3010, 0.7450, 0.9330], 'filled', 'd', 'MarkerEdgeColor', 'white', 'LineWidth', 1.5, 'HandleVisibility', 'off');

xlabel('Number of Iterations', 'FontSize', 13, 'FontWeight', 'bold');
ylabel('Utility Value', 'FontSize', 13, 'FontWeight', 'bold');
title(sprintf('%d Households', num_users), 'FontSize', 14, 'FontWeight', 'bold');
legend('Location', 'southeast', 'FontSize', 11, 'Box', 'on', 'LineWidth', 1.5);
set(gca, 'FontSize', 11, 'LineWidth', 1.5);
grid on; grid minor;
set(gca, 'GridAlpha', 0.3, 'MinorGridAlpha', 0.15);

% Plot 3: 30 Households
fig3 = figure('Position', [100, 650, 700, 500]);
hold on; grid on;

num_users = results(3).num_users;

% GA line
GA_smooth = smooth_line(results(3).GA_mean_utility * 1000, smooth_factor);
plot(linspace(1, length(results(3).GA_mean_utility), length(GA_smooth)), GA_smooth, '-', 'LineWidth', 3, ...
     'DisplayName', 'GA', 'Color', [0.8500, 0.3250, 0.0980]);
scatter(1:length(results(3).GA_mean_utility), results(3).GA_mean_utility * 1000, 60, ...
     [0.8500, 0.3250, 0.0980], 'filled', 'o', 'MarkerEdgeColor', 'white', 'LineWidth', 1.5, 'HandleVisibility', 'off');

% PSO line
PSO_smooth = smooth_line(results(3).PSO_mean_utility * 1000, smooth_factor);
plot(linspace(1, length(results(3).PSO_mean_utility), length(PSO_smooth)), PSO_smooth, '-', 'LineWidth', 3, ...
     'DisplayName', 'PSO', 'Color', [0.9290, 0.6940, 0.1250]);
scatter(1:length(results(3).PSO_mean_utility), results(3).PSO_mean_utility * 1000, 60, ...
     [0.9290, 0.6940, 0.1250], 'filled', 's', 'MarkerEdgeColor', 'white', 'LineWidth', 1.5, 'HandleVisibility', 'off');

% AUCGENPSO line
AUCGENPSO_smooth = smooth_line(results(3).AUCGENPSO_mean_utility * 1000, smooth_factor);
plot(linspace(1, length(results(3).AUCGENPSO_mean_utility), length(AUCGENPSO_smooth)), AUCGENPSO_smooth, '-', 'LineWidth', 3, ...
     'DisplayName', 'AUCGENPSO', 'Color', [0.4660, 0.6740, 0.1880]);
scatter(1:length(results(3).AUCGENPSO_mean_utility), results(3).AUCGENPSO_mean_utility * 1000, 70, ...
     [0.4660, 0.6740, 0.1880], 'filled', '^', 'MarkerEdgeColor', 'white', 'LineWidth', 1.5, 'HandleVisibility', 'off');

% Nash Equilibrium line
Nash_smooth = smooth_line(results(3).Nash_mean_utility * 1000, smooth_factor);
plot(linspace(1, length(results(3).Nash_mean_utility), length(Nash_smooth)), Nash_smooth, '-', 'LineWidth', 3, ...
     'DisplayName', 'Nash Equilibrium', 'Color', [0.3010, 0.7450, 0.9330]);
scatter(1:length(results(3).Nash_mean_utility), results(3).Nash_mean_utility * 1000, 70, ...
     [0.3010, 0.7450, 0.9330], 'filled', 'd', 'MarkerEdgeColor', 'white', 'LineWidth', 1.5, 'HandleVisibility', 'off');

xlabel('Number of Iterations', 'FontSize', 13, 'FontWeight', 'bold');
ylabel('Utility Value', 'FontSize', 13, 'FontWeight', 'bold');
title(sprintf('%d Households', num_users), 'FontSize', 14, 'FontWeight', 'bold');
legend('Location', 'southeast', 'FontSize', 11, 'Box', 'on', 'LineWidth', 1.5);
set(gca, 'FontSize', 11, 'LineWidth', 1.5);
grid on; grid minor;
set(gca, 'GridAlpha', 0.3, 'MinorGridAlpha', 0.15);

%% ============================================================================
% 4. SUMMARY TABLE
% ============================================================================

fprintf('\n\n========================================================================\n');
fprintf('SUMMARY: ALGORITHM COMPARISON ACROSS ALL SCENARIOS\n');
fprintf('========================================================================\n\n');

for scenario_idx = 1:3
    num_users = results(scenario_idx).num_users;
    fprintf('Number of Users: %d\n', num_users);
    fprintf('%-15s | %12s | %12s | %12s\n', 'Algorithm', 'Avg Iter', 'Final Utility', 'Conv. Rate');
    fprintf('%s\n', repmat('-', 1, 65));
    
    GA_final = results(scenario_idx).GA_mean_utility(end);
    PSO_final = results(scenario_idx).PSO_mean_utility(end);
    AUCGENPSO_final = results(scenario_idx).AUCGENPSO_mean_utility(end);
    Nash_final = results(scenario_idx).Nash_mean_utility(end);
    
    GA_avg_iter = mean(results(scenario_idx).GA_iterations);
    PSO_avg_iter = mean(results(scenario_idx).PSO_iterations);
    AUCGENPSO_avg_iter = mean(results(scenario_idx).AUCGENPSO_iterations);
    Nash_avg_iter = mean(results(scenario_idx).Nash_iterations);
    
    fprintf('%-15s | %12.2f | %12.4f | %12.4f\n', 'GA', GA_avg_iter, GA_final, GA_final / GA_avg_iter);
    fprintf('%-15s | %12.2f | %12.4f | %12.4f\n', 'PSO', PSO_avg_iter, PSO_final, PSO_final / PSO_avg_iter);
    fprintf('%-15s | %12.2f | %12.4f | %12.4f\n', 'AUCGENPSO', AUCGENPSO_avg_iter, AUCGENPSO_final, AUCGENPSO_final / AUCGENPSO_avg_iter);
    fprintf('%-15s | %12.2f | %12.4f | %12.4f\n', 'Nash Eq', Nash_avg_iter, Nash_final, Nash_final / Nash_avg_iter);
    fprintf('\n');
end

fprintf('Conv. Rate = Final Utility / Average Iterations (Higher is Better)\n\n');

%% ============================================================================
% 5. ALGORITHM IMPLEMENTATIONS
% ============================================================================

%% GENETIC ALGORITHM
function [fitness_history, convergence_iter] = GA_WDP(num_users, avg_loads, ESS_capacity, GA_params, conv_tol)
    
    pop_size = GA_params.population_size;
    max_gen = GA_params.max_generations;
    crossover_rate = GA_params.crossover_rate;
    mutation_rate = GA_params.mutation_rate;
    elitism_count = GA_params.elitism;
    
    population = randi([50, 250], pop_size, num_users);
    
    for i = 1:pop_size
        total = sum(population(i, :));
        if total > ESS_capacity
            population(i, :) = round(population(i, :) / total * ESS_capacity);
        end
    end
    
    fitness_history = zeros(max_gen, 1);
    best_fitness = -inf;
    stagnation_count = 0;
    convergence_iter = max_gen;
    
    for gen = 1:max_gen
        
        fitness = zeros(pop_size, 1);
        for idx = 1:pop_size
            fitness(idx) = compute_welfare(population(idx, :), avg_loads, ESS_capacity);
        end
        
        [current_best, best_idx] = max(fitness);
        fitness_history(gen) = current_best;
        
        if abs(current_best - best_fitness) < conv_tol
            stagnation_count = stagnation_count + 1;
        else
            stagnation_count = 0;
            best_fitness = current_best;
        end
        
        if stagnation_count >= 20 && gen > 30
            convergence_iter = gen;
            fitness_history = fitness_history(1:gen);
            return;
        end
        
        [~, sorted_idx] = sort(fitness, 'descend');
        elite_pop = population(sorted_idx(1:elitism_count), :);
        
        new_population = elite_pop;
        while size(new_population, 1) < pop_size
            parent1_idx = randsample(pop_size, 1);
            parent2_idx = randsample(pop_size, 1);
            
            if rand < crossover_rate
                mask = rand(1, num_users) < 0.5;
                child = population(parent1_idx, :);
                child(mask) = population(parent2_idx, mask);
            else
                child = population(parent1_idx, :);
            end
            
            if rand < mutation_rate
                mut_idx = randi(num_users);
                child(mut_idx) = max(50, min(250, child(mut_idx) + randn * 20));
            end
            
            total = sum(child);
            if total > ESS_capacity
                child = round(child / total * ESS_capacity);
            end
            
            new_population = [new_population; child];
        end
        
        population = new_population(1:pop_size, :);
    end
end

%% PARTICLE SWARM OPTIMIZATION
function [fitness_history, convergence_iter] = PSO_WDP(num_users, avg_loads, ESS_capacity, PSO_params, conv_tol)
    
    pop_size = PSO_params.population_size;
    max_iter = PSO_params.max_iterations;
    c1 = PSO_params.c1;
    c2 = PSO_params.c2;
    inertia = PSO_params.inertia;
    inertia_decay = PSO_params.inertia_decay;
    min_inertia = PSO_params.min_inertia;
    
    position = randi([50, 250], pop_size, num_users);
    for i = 1:pop_size
        total = sum(position(i, :));
        if total > ESS_capacity
            position(i, :) = round(position(i, :) / total * ESS_capacity);
        end
    end
    
    velocity = (rand(pop_size, num_users) - 0.5) * 20;
    
    fitness_history = zeros(max_iter, 1);
    pbest_position = position;
    pbest_fitness = zeros(pop_size, 1);
    
    for idx = 1:pop_size
        pbest_fitness(idx) = compute_welfare(position(idx, :), avg_loads, ESS_capacity);
    end
    
    [gbest_fitness, gbest_idx] = max(pbest_fitness);
    gbest_position = position(gbest_idx, :);
    
    best_fitness = gbest_fitness;
    stagnation_count = 0;
    convergence_iter = max_iter;
    
    for iter = 1:max_iter
        inertia = max(min_inertia, inertia * inertia_decay);
        
        for idx = 1:pop_size
            r1 = rand(1, num_users);
            r2 = rand(1, num_users);
            
            velocity(idx, :) = inertia * velocity(idx, :) + ...
                              c1 * r1 .* (pbest_position(idx, :) - position(idx, :)) + ...
                              c2 * r2 .* (gbest_position - position(idx, :));
            
            velocity(idx, :) = max(min(velocity(idx, :), 20), -20);
            position(idx, :) = position(idx, :) + velocity(idx, :);
            position(idx, :) = max(50, min(250, position(idx, :)));
            
            total = sum(position(idx, :));
            if total > ESS_capacity
                position(idx, :) = round(position(idx, :) / total * ESS_capacity);
            end
        end
        
        for idx = 1:pop_size
            fitness = compute_welfare(position(idx, :), avg_loads, ESS_capacity);
            if fitness > pbest_fitness(idx)
                pbest_fitness(idx) = fitness;
                pbest_position(idx, :) = position(idx, :);
            end
        end
        
        [current_best, best_idx] = max(pbest_fitness);
        fitness_history(iter) = current_best;
        
        if current_best > gbest_fitness
            gbest_fitness = current_best;
            gbest_position = pbest_position(best_idx, :);
        end
        
        if abs(current_best - best_fitness) < conv_tol
            stagnation_count = stagnation_count + 1;
        else
            stagnation_count = 0;
            best_fitness = current_best;
        end
        
        if stagnation_count >= 20 && iter > 30
            convergence_iter = iter;
            fitness_history = fitness_history(1:iter);
            return;
        end
    end
end

%% AUCGENPSO - HYBRID ALGORITHM
function [fitness_history, convergence_iter] = AUCGENPSO_WDP(num_users, avg_loads, ESS_capacity, AUCGENPSO_params, conv_tol)
    
    pop_size = AUCGENPSO_params.population_size;
    max_iter = AUCGENPSO_params.max_iterations;
    wGA = AUCGENPSO_params.wGA;
    wPSO = AUCGENPSO_params.wPSO;
    wAUC = AUCGENPSO_params.wAUC;
    auction_interval = AUCGENPSO_params.auction_interval;
    
    population = randi([50, 250], pop_size, num_users);
    for i = 1:pop_size
        total = sum(population(i, :));
        if total > ESS_capacity
            population(i, :) = round(population(i, :) / total * ESS_capacity);
        end
    end
    
    velocity = (rand(pop_size, num_users) - 0.5) * 20;
    
    fitness_history = zeros(max_iter, 1);
    pbest_position = population;
    pbest_fitness = zeros(pop_size, 1);
    
    for idx = 1:pop_size
        pbest_fitness(idx) = compute_welfare(population(idx, :), avg_loads, ESS_capacity);
    end
    
    [gbest_fitness, gbest_idx] = max(pbest_fitness);
    gbest_position = population(gbest_idx, :);
    
    best_fitness = gbest_fitness;
    stagnation_count = 0;
    convergence_iter = max_iter;
    inertia = 0.7;
    
    for iter = 1:max_iter
        
        % GA Component
        if rand < wGA
            p1 = randi(pop_size);
            p2 = randi(pop_size);
            child = population(p1, :);
            mask = rand(1, num_users) < 0.5;
            child(mask) = population(p2, mask);
            
            if rand < 0.05
                m_idx = randi(num_users);
                child(m_idx) = max(50, min(250, child(m_idx) + randn * 20));
            end
            
            total = sum(child);
            if total > ESS_capacity
                child = round(child / total * ESS_capacity);
            end
            
            population(randi(pop_size), :) = child;
        end
        
        % PSO Component
        if rand < wPSO
            inertia = max(0.4, inertia * 0.9);
            for idx = 1:pop_size
                r1 = rand(1, num_users);
                r2 = rand(1, num_users);
                velocity(idx, :) = inertia * velocity(idx, :) + ...
                                  1.8 * r1 .* (pbest_position(idx, :) - population(idx, :)) + ...
                                  1.8 * r2 .* (gbest_position - population(idx, :));
                velocity(idx, :) = max(min(velocity(idx, :), 20), -20);
                population(idx, :) = population(idx, :) + velocity(idx, :);
                population(idx, :) = max(50, min(250, population(idx, :)));
                
                total = sum(population(idx, :));
                if total > ESS_capacity
                    population(idx, :) = round(population(idx, :) / total * ESS_capacity);
                end
            end
        end
        
        % Auction Refinement Component
        if mod(iter, auction_interval) == 0 && rand < wAUC
            fitness_vals = zeros(pop_size, 1);
            for idx = 1:pop_size
                fitness_vals(idx) = compute_welfare(population(idx, :), avg_loads, ESS_capacity);
            end
            
            [~, top_idx] = sort(fitness_vals, 'descend');
            elite_count = max(1, ceil(pop_size * 0.2));
            
            for k = 1:elite_count
                refined = population(top_idx(k), :);
                adj_idx = randi(num_users);
                refined(adj_idx) = max(50, min(250, refined(adj_idx) + randn * 10));
                
                total = sum(refined);
                if total > ESS_capacity
                    refined = round(refined / total * ESS_capacity);
                end
                
                population(top_idx(k), :) = refined;
            end
        end
        
        % Evaluate fitness
        for idx = 1:pop_size
            fitness = compute_welfare(population(idx, :), avg_loads, ESS_capacity);
            if fitness > pbest_fitness(idx)
                pbest_fitness(idx) = fitness;
                pbest_position(idx, :) = population(idx, :);
            end
        end
        
        [current_best, best_idx] = max(pbest_fitness);
        fitness_history(iter) = current_best;
        
        if current_best > gbest_fitness
            gbest_fitness = current_best;
            gbest_position = pbest_position(best_idx, :);
        end
        
        if abs(current_best - best_fitness) < conv_tol
            stagnation_count = stagnation_count + 1;
        else
            stagnation_count = 0;
            best_fitness = current_best;
        end
        
        if stagnation_count >= 20 && iter > 30
            convergence_iter = iter;
            fitness_history = fitness_history(1:iter);
            return;
        end
    end
end

%% NASH EQUILIBRIUM
function [fitness_history, convergence_iter] = Nash_Equilibrium_WDP(num_users, avg_loads, ESS_capacity, Nash_params, conv_tol)
    
    max_iter = Nash_params.max_iterations;
    epsilon_NE = Nash_params.epsilon_NE;
    
    strategy = randi([50, 250], 1, num_users);
    total = sum(strategy);
    if total > ESS_capacity
        strategy = round(strategy / total * ESS_capacity);
    end
    
    fitness_history = zeros(max_iter, 1);
    best_fitness = compute_welfare(strategy, avg_loads, ESS_capacity);
    
    stable_count = 0;
    convergence_iter = max_iter;
    
    for iter = 1:max_iter
        
        payoffs = zeros(1, num_users);
        for i = 1:num_users
            payoffs(i) = compute_payoff(i, strategy, avg_loads);
        end
        
        is_stable = true;
        for i = 1:num_users
            best_payoff = payoffs(i);
            best_response = strategy(i);
            
            for alt = max(50, strategy(i) - 20):10:min(250, strategy(i) + 20)
                if alt ~= strategy(i)
                    test_strat = strategy;
                    test_strat(i) = alt;
                    
                    test_total = sum(test_strat);
                    if test_total > ESS_capacity
                        test_strat = round(test_strat / test_total * ESS_capacity);
                    end
                    
                    alt_payoff = compute_payoff(i, test_strat, avg_loads);
                    
                    if alt_payoff > best_payoff + epsilon_NE
                        best_payoff = alt_payoff;
                        best_response = alt;
                        is_stable = false;
                    end
                end
            end
            
            if best_response ~= strategy(i)
                strategy(i) = best_response;
            end
        end
        
        total = sum(strategy);
        if total > ESS_capacity
            strategy = round(strategy / total * ESS_capacity);
        end
        
        current_fitness = compute_welfare(strategy, avg_loads, ESS_capacity);
        fitness_history(iter) = current_fitness;
        
        if is_stable
            stable_count = stable_count + 1;
        else
            stable_count = 0;
        end
        
        if stable_count >= ceil(num_users * 0.8) && iter > 30
            convergence_iter = iter;
            fitness_history = fitness_history(1:iter);
            return;
        end
    end
end

%% COMPUTE SOCIAL WELFARE
function welfare = compute_welfare(allocation, avg_loads, ESS_capacity)
    
    allocation = max(allocation, 0);
    total = sum(allocation);
    
    if total > ESS_capacity
        allocation = round(allocation / total * ESS_capacity);
    end
    
    % Consumer surplus
    consumer_surplus = 0;
    for i = 1:length(allocation)
        utility_i = 8.5 * log(allocation(i) + 1) * (avg_loads(i) / 4.24);
        cost_i = (allocation(i) / ESS_capacity) * (ESS_capacity * 0.228);
        consumer_surplus = consumer_surplus + utility_i - cost_i;
    end
    
    % Producer surplus
    total_revenue = sum(allocation) * 0.15;
    total_cost = sum(allocation) * 0.10;
    producer_surplus = total_revenue - total_cost;
    
    % Social welfare
    welfare = max(0, (consumer_surplus + producer_surplus) / ESS_capacity);
end

%% COMPUTE HOUSEHOLD PAYOFF
function payoff = compute_payoff(household_idx, strategy, avg_loads)
    allocation = strategy(household_idx);
    total_alloc = sum(strategy);
    
    if total_alloc == 0
        payoff = 0;
        return;
    end
    
    utility = 8.5 * log(allocation + 1);
    cost = (allocation / total_alloc) * (total_alloc * 0.15);
    payoff = utility - cost;
end